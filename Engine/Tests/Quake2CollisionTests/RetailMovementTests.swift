// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Collision
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Player movement in retail maps", .tags(.retailData, .parity), .enabled(if: RetailData.isAvailable))
struct RetailMovementTests {
    /// The maps of the capture, each with its game and its seed.
    static let maps = [
        ("maps/base1.bsp", "baseq2", 0x4500), ("maps/cool1.bsp", "baseq2", 0x450A),
        ("maps/city1.bsp", "baseq2", 0x4514), ("maps/city3.bsp", "baseq2", 0x451E),
        ("maps/waste2.bsp", "baseq2", 0x4528), ("maps/q2dm4.bsp", "baseq2", 0x4532),
        ("maps/xsewer2.bsp", "xatrix", 0x453C), ("maps/badlands.bsp", "xatrix", 0x4546),
        ("maps/rammo2.bsp", "rogue", 0x4550), ("maps/rdm7.bsp", "rogue", 0x455A),
    ]

    @Test("T4.5: 100,000 seeded commands, every field after every command", .tags(.long), arguments: maps)
    func commands(name: String, game: String, seed: Int) async throws {
        let rows = try Fixture(named: "reference-movement.tsv").rows.filter { $0[0] == name }
        #expect(rows.count == 10)
        let file = try RetailMaps().file(named: name, of: game)
        let map = CollisionMap(file)
        let spots = try SeededSpots(file)
        let results = await StageExecution.parallel.map(Array(rows.indices)) { row in
            var player = SeededPlayer(map: map, spots: spots, seed: UInt64(seed + row))
            return player.row()
        }
        for (result, row) in zip(results, rows) { #expect(result == Array(row[2...]), "\(name) \(row[1])") }
    }

    @Test(
        "T4.6: stuck starts, commands of no time and of 250 ms, and extreme numbers",
        arguments: [("maps/base1.bsp", "baseq2", 0x4600), ("maps/rammo2.bsp", "rogue", 0x4601)])
    func edges(name: String, game: String, seed: Int) throws {
        let rows = try Fixture(named: "reference-edges.tsv").rows.filter { $0[0] == name }
        #expect(rows.count == 10)
        var world = SeededWorld(map: CollisionMap(try RetailMaps().file(named: name, of: game)))
        var generator = SeededGenerator(seed: UInt64(seed))
        for row in rows {
            var digest = CollisionDigest()
            for _ in 0..<500 { digest.add(Self.edgeCase(in: &world, using: &generator)) }
            #expect(digest.text == row[2], "\(name) \(row[1])")
        }
    }

    /// Runs one command with any numbers from any place (`edge_case`).
    ///
    /// - Parameters:
    ///   - world: What the player meets.
    ///   - generator: The source of the numbers.
    /// - Returns: What the command gave.
    private static func edgeCase(
        in world: inout SeededWorld, using generator: inout SeededGenerator
    ) -> MovementResult<Int> {
        var state = MovementState()
        var command = UserCommand()
        var center = SIMD3<Float>.zero
        let bounds = world.map.models[0].bounds
        for axis in 0..<3 {
            center[axis] = generator.number(from: bounds.minimum[axis], to: bounds.maximum[axis])
            state.origin[axis] = Int16(truncatingIfNeeded: Int32(center[axis] * 8))
            state.velocity[axis] = Int16(truncatingIfNeeded: generator.next())
            state.angleOffsets[axis] = Int16(truncatingIfNeeded: generator.next())
            command.angles[axis] = Int16(truncatingIfNeeded: generator.next())
        }
        command.forward = Int16(truncatingIfNeeded: generator.next())
        command.side = Int16(truncatingIfNeeded: generator.next())
        command.up = Int16(truncatingIfNeeded: generator.next())
        command.milliseconds = [0, 1, 7, 250, 255, 16][generator.number(below: 6)]
        state.kind = MovementState.Kind(rawValue: UInt8(generator.number(below: 5))) ?? .normal
        state.flags = MovementState.Flags(rawValue: UInt8(generator.number(below: 128)))
        state.timer = generator.number(below: 2) != 0 ? 0 : UInt8(generator.number(below: 256))
        state.gravity = Int16(truncatingIfNeeded: generator.next())
        let isMoved = generator.number(below: 2) != 0
        if generator.number(below: 2) != 0 {
            for axis in 0..<3 { state.velocity[axis] /= 4 }
        }
        world.placeMovers(near: center, using: &generator)
        return PlayerMovement.run(command, from: state, wasMoved: isMoved, in: &world)
    }
}

/// A player who does what the reference's program makes its player do (`movement_row`).
private struct SeededPlayer {
    /// What the player meets.
    private var world: SeededWorld

    /// Where a stretch can begin.
    private let spots: SeededSpots

    /// The source of the commands.
    private var generator: SeededGenerator

    /// The player.
    private var state = MovementState()

    /// The command that is given again and again.
    private var command = UserCommand()

    /// How far the player turns with each command.
    private var turning = 0

    /// Puts a player into a map.
    ///
    /// - Parameters:
    ///   - map: The map.
    ///   - spots: Where a stretch can begin.
    ///   - seed: The seed of the row.
    init(map: CollisionMap, spots: SeededSpots, seed: UInt64) {
        world = SeededWorld(map: map)
        self.spots = spots
        generator = SeededGenerator(seed: seed)
    }

    /// Runs 1,000 commands.
    ///
    /// - Returns: The last five columns of the capture's row.
    mutating func row() -> [String] {
        var digest = CollisionDigest()
        var counts = [0, 0, 0, 0]
        var left = 0
        var stretches = 0
        let hasAirAcceleration = generator.number(below: 4) == 0
        for step in 0..<1000 {
            if left == 0 {
                if stretches % 10 == 0 { startAnew() }
                stretches += 1
                beginStretch()
                left = generator.number(below: 20) + 1
            }
            left -= 1
            command.angles.y = Int16(truncatingIfNeeded: Int(command.angles.y) + turning)
            let result = PlayerMovement.run(
                command, from: state, wasMoved: generator.number(below: 8) == 0,
                hasAirAcceleration: hasAirAcceleration, in: &world)
            state = result.state
            command = result.command
            digest.add(result)
            counts[0] += result.ground != nil ? 1 : 0
            counts[1] += (result.ground ?? 0) > 1 ? 1 : 0
            counts[2] += result.liquidDepth > 0 ? 1 : 0
            counts[3] += result.touched.count > 0 ? 1 : 0
            world.moveMovers(step: step, seconds: Float(command.milliseconds) * 0.001)
        }
        return counts.map { String($0) } + [digest.text]
    }

    /// Puts the player somewhere else.
    private mutating func startAnew() {
        state = MovementState()
        command = UserCommand()
        let spot = spots.spot(using: &generator)
        for axis in 0..<3 { state.origin[axis] = Int16(truncatingIfNeeded: Int32(spot.origin[axis] * 8)) }
        command.angles.y = Int16(truncatingIfNeeded: Int32(spot.yaw * 65536 / 360))
        world.placeMovers(near: spot.origin, using: &generator)
    }

    /// Chooses what the player does next, and now and then what the game does to the player (`begin_stretch`).
    private mutating func beginStretch() {
        let speeds: [Int16] = [0, 400, 400, 400, 200, -200, -400, 0]
        command.forward = speeds[generator.number(below: 8)]
        command.side = speeds[generator.number(below: 8)] / 2
        command.up = [0, 0, 0, 0, 400, 400, -400, 20][generator.number(below: 8)]
        command.milliseconds = [8, 10, 11, 12, 16, 16, 25, 33, 50, 100, 1, 0][generator.number(below: 12)]
        command.angles.x = Int16(truncatingIfNeeded: (generator.number(below: 181) - 90) * 65536 / 360)
        turning = generator.number(below: 3) != 0 ? 0 : generator.number(below: 1024) - 512
        state.kind = .normal
        if generator.number(below: 10) == 0 {
            state.kind = MovementState.Kind(rawValue: UInt8(generator.number(below: 5))) ?? .normal
        }
        state.gravity = [800, 800, 800, 800, 800, 400, 100, -200][generator.number(below: 8)]
        if generator.number(below: 10) == 0 {
            for axis in 0..<3 { state.velocity[axis] = Int16(generator.number(below: 16_001) - 8000) }
        }
        if generator.number(below: 20) == 0 {
            state.flags.insert(.teleported)
            state.timer = 14
        }
        if generator.number(below: 20) == 0 {
            for axis in 0..<3 { state.angleOffsets[axis] = Int16(generator.number(below: 65_536) - 32_768) }
        }
    }
}
