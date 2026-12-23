// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Collision
import Quake2Foundation
import Testing

/// A place without a map file: boxes, a floor of rock at height 0, and perhaps a liquid up to some height.
private struct Yard: MovementWorld {
    /// The solid boxes beside the floor.
    var boxes: [BoundingBox] = []

    /// What fills the place up to ``surface``.
    var liquid: Contents = []

    /// The height that the liquid reaches.
    var surface: Float = 0

    /// What the traces need to remember.
    private var workspace = TraceWorkspace()

    /// The floor, as a box that nobody gets to the end of.
    private static let floor = BoundingBox(from: SIMD3(-9000, -9000, -64), to: SIMD3(9000, 9000, 0))

    /// Creates an empty yard.
    init() {}

    mutating func trace(from start: SIMD3<Float>, to end: SIMD3<Float>, box: BoundingBox) -> MovementContact<Int> {
        let query = TraceQuery(from: start, to: end, box: box, mask: .playerSolidMask)
        var best = MovementContact<Int>(trace: TraceResult(reaching: end), entity: nil)
        for (index, solid) in ([Self.floor] + boxes).enumerated() where !best.trace.isAllSolid {
            let trace = CollisionMap.empty.trace(
                query, against: .box(solid), placedAt: Placement(origin: .zero), using: &workspace)
            guard trace.isAllSolid || trace.startsSolid || trace.fraction < best.trace.fraction else { continue }
            best = MovementContact(trace: trace, entity: index)
        }
        return best
    }

    mutating func contents(at point: SIMD3<Float>) -> Contents {
        if point.z < 0 || boxes.contains(where: { all(point .>= $0.minimum) && all(point .< $0.maximum) }) {
            return .solid
        }
        return point.z < surface ? liquid : []
    }
}

@Suite("Player movement in a place made by hand")
struct MovementTests {
    /// Returns a player at a height above the floor.
    ///
    /// - Parameter height: The height of the player's origin, which is 24 above the feet.
    /// - Returns: The state, with the retail game's gravity.
    private static func player(at height: Float) -> MovementState {
        var state = MovementState()
        state.origin.z = Int16(height * 8)
        state.gravity = 800
        return state
    }

    /// Returns a command.
    ///
    /// - Parameters:
    ///   - milliseconds: How long it holds.
    ///   - forward: How fast to walk.
    ///   - up: Whether to jump, or to duck.
    /// - Returns: The command.
    private static func command(_ milliseconds: UInt8, forward: Int16 = 0, up: Int16 = 0) -> UserCommand {
        var command = UserCommand()
        command.milliseconds = milliseconds
        command.forward = forward
        command.up = up
        return command
    }

    /// Runs one command after another.
    ///
    /// - Parameters:
    ///   - count: How many times to run it.
    ///   - command: The command.
    ///   - state: The player, who is moved.
    ///   - world: The place.
    /// - Returns: What the last one gave.
    private static func run(
        _ count: Int, _ command: UserCommand, _ state: inout MovementState, in world: inout Yard
    ) -> MovementResult<Int> {
        var result = PlayerMovement.run(command, from: state, in: &world)
        for _ in 1..<count { result = PlayerMovement.run(command, from: result.state, in: &world) }
        state = result.state
        return result
    }

    @Test("4.6: a player speeds up to 300 units a second and stops again")
    func walking() {
        var yard = Yard()
        var state = Self.player(at: 24.125)
        let walk = Self.run(60, Self.command(16, forward: 400), &state, in: &yard)
        #expect(walk.ground == 0 && state.flags == .onGround)
        #expect((2380...2400).contains(state.velocity.x) && state.velocity.y == 0)
        #expect(walk.viewHeight == 22 && walk.touched.count == 2 && walk.touched[2] == nil)
        _ = Self.run(60, Self.command(16), &state, in: &yard)
        #expect(state.velocity == .zero)
    }

    @Test("4.6: 18 units are a step and 19 are a wall", arguments: [(Float(18), true), (19, false)])
    func steps(height: Float, isStep: Bool) {
        var yard = Yard()
        yard.boxes = [BoundingBox(from: SIMD3(64, -64, 0), to: SIMD3(500, 64, height))]
        var state = Self.player(at: 24.125)
        let result = Self.run(40, Self.command(16, forward: 400), &state, in: &yard)
        #expect((state.origin.x > 64 * 8) == isStep)
        #expect((result.ground == 1) == isStep)
        #expect(state.origin.z == Int16(isStep ? 24 + height : 24) * 8 + 1)
    }

    @Test("4.6: a player who ducks fits below a low ceiling and can't stand up there")
    func ducking() {
        var yard = Yard()
        yard.boxes = [BoundingBox(from: SIMD3(32, -64, 40), to: SIMD3(500, 64, 90))]
        var state = Self.player(at: 24.125)
        _ = Self.run(20, Self.command(16, forward: 400), &state, in: &yard)
        #expect(state.origin.x < 32 * 8)
        let crawl = Self.run(120, Self.command(16, forward: 400, up: -400), &state, in: &yard)
        #expect(state.origin.x > 64 * 8 && state.velocity.x <= 800)
        #expect(crawl.viewHeight == -2 && crawl.box.maximum.z == 4)
        _ = Self.run(1, Self.command(16), &state, in: &yard)
        #expect(state.flags.contains(.ducked))
        state.origin.x = 0
        #expect(Self.run(1, Self.command(16), &state, in: &yard).viewHeight == 22)
    }

    @Test("4.7: numbers are cut to eighths towards zero, and a player in rock goes to the nearest free place")
    func snapping() {
        var yard = Yard()
        // Exactly on the floor counts as stuck in it.
        var state = Self.player(at: 24)
        let stay = PlayerMovement.run(Self.command(0), from: state, in: &yard)
        #expect(stay.state.origin == SIMD3(0, 0, 192))
        let moved = PlayerMovement.run(Self.command(0), from: state, wasMoved: true, in: &yard)
        #expect(moved.state.origin == SIMD3(0, 0, 193))
        state.origin = SIMD3(0, 0, 4000)
        state.velocity = SIMD3(15, -15, 0)
        let slow = PlayerMovement.run(Self.command(16), from: state, in: &yard)
        #expect(slow.state.origin == SIMD3(0, 0, 3998) && slow.state.velocity == SIMD3(15, -15, -102))
        state.angleOffsets = SIMD3(0, 16384, 0)
        var turned = Self.command(0)
        turned.angles = SIMD3(20_000, 16384, 0)
        let view = PlayerMovement.run(turned, from: state, in: &yard).viewAngles
        #expect(view.x == 89 && abs(view.y) == 180)
    }

    @Test(
        "B-4.5, B-4.11: a swimmer rises slower in a liquid that isn't only that, as on a server",
        arguments: [
            (.water, 953), (.slime, 801), (.lava, 572), ([.water, .translucent], 572),
            ([.water, .detail], 572), ([.water, .monster], 572), ([.slime, .monster], 572),
        ] as [(Contents, Int16)])
    func swimmingUp(liquid: Contents, speed: Int16) {
        var yard = Yard()
        yard.liquid = liquid
        yard.surface = 500
        var state = Self.player(at: 200)
        let result = Self.run(1, Self.command(16, up: 400), &state, in: &yard)
        #expect(result.liquidDepth == 3 && result.liquid == liquid)
        #expect(state.velocity.z == speed)
    }

    @Test(
        "B-4.9: nobody looks further than 89 degrees up or down",
        arguments: [(Float(-100), Float(-89)), (-179, -89), (-89, -89), (-45, -45), (45, 45), (100, 89), (179, 89)])
    func viewLimits(pitch: Float, expected: Float) {
        var yard = Yard()
        var command = Self.command(16)
        command.angles.x = Int16(pitch * 65536 / 360)
        let result = PlayerMovement.run(command, from: Self.player(at: 24.125), in: &yard)
        #expect(abs(result.viewAngles.x - expected) < 0.01)
    }

    @Test("B-4.6: sv_airaccelerate only turns steering in the air on")
    func airAcceleration() {
        var yard = Yard()
        let state = Self.player(at: 400)
        let command = Self.command(16, forward: 400)
        let plain = PlayerMovement.run(command, from: state, in: &yard)
        let steered = PlayerMovement.run(command, from: state, hasAirAcceleration: true, in: &yard)
        #expect(plain.state.velocity.x == 38 && steered.state.velocity.x == 240)
    }

    @Test("B-4.7: a speed of 4,096 or more starts again from below")
    func speedLimit() {
        var yard = Yard()
        var state = Self.player(at: 4000)
        state.velocity.z = -4090 * 8
        #expect(Self.run(1, Self.command(16), &state, in: &yard).state.velocity.z == 32714)
    }

    @Test(
        "B-4.8: how high a jump goes depends on the length of the commands",
        arguments: [(UInt8(1), Int16(188)), (8, 331), (11, 336), (25, 339), (50, 313)])
    func jumpHeight(milliseconds: UInt8, height: Int16) {
        var yard = Yard()
        var state = Self.player(at: 24.125)
        _ = Self.run(1, Self.command(milliseconds), &state, in: &yard)
        var top = state.origin.z
        for _ in 0..<(800 / Int(milliseconds)) {
            _ = Self.run(1, Self.command(milliseconds, up: 400), &state, in: &yard)
            top = max(top, state.origin.z)
        }
        // How high the feet come above the floor, in eighths of a unit.
        #expect(top - 24 * 8 == height)
    }

    @Test(
        "4.6: the jump key counts from 10 up, and only once until it is let go",
        arguments: [(Int16(9), false), (10, true)])
    func jumpKey(up: Int16, isJump: Bool) {
        var yard = Yard()
        var state = Self.player(at: 24.125)
        _ = Self.run(1, Self.command(16, up: up), &state, in: &yard)
        #expect((state.velocity.z > 0) == isJump && state.flags.contains(.jumpHeld) == isJump)
        _ = Self.run(100, Self.command(16, up: up), &state, in: &yard)
        #expect(state.velocity.z == 0 && state.flags.contains(.onGround))
    }

    @Test("B-4.8: the wait after a hard landing is counted in commands when they are short")
    func landingTime() {
        var yard = Yard()
        var state = Self.player(at: 24.5)
        state.velocity.z = -300 * 8
        _ = Self.run(1, Self.command(1), &state, in: &yard)
        #expect(state.flags.contains(.landed) && state.timer == 18)
        _ = Self.run(17, Self.command(1, up: 400), &state, in: &yard)
        #expect(state.flags.contains(.landed) && state.timer == 1)
        _ = Self.run(1, Self.command(1, up: 400), &state, in: &yard)
        #expect(!state.flags.contains(.landed))
    }

    @Test("B-4.10: a spectator flies through rock, and without keys pressed stops at once but keeps the speed")
    func spectator() {
        var yard = Yard()
        var state = Self.player(at: 24.125)
        state.kind = .spectator
        var down = Self.command(16, forward: 400)
        down.angles.x = 16_000
        let flight = Self.run(60, down, &state, in: &yard)
        #expect(state.origin.z < -64 * 8 && flight.box == .point && flight.ground == nil)
        let place = state.origin
        _ = Self.run(1, Self.command(16), &state, in: &yard)
        #expect(state.origin == place && state.velocity != .zero)
    }

    @Test("4.6: a frozen player's command does nothing, and the dead only slide to a stop")
    func helpless() {
        var yard = Yard()
        var state = Self.player(at: 24.125)
        state.velocity.x = 800
        state.kind = .frozen
        let frozen = PlayerMovement.run(Self.command(16, forward: 400), from: state, in: &yard)
        #expect(frozen.state == state && frozen.command == Self.command(16))
        state.kind = .dead
        let slide = Self.run(1, Self.command(16, forward: 400), &state, in: &yard)
        #expect(state.velocity.x > 0 && state.velocity.x < 640 && slide.box.maximum.z == 4)
        _ = Self.run(20, Self.command(16, forward: 400), &state, in: &yard)
        #expect(state.velocity == .zero)
        state.kind = .gib
        #expect(Self.run(1, Self.command(16), &state, in: &yard).viewHeight == 8)
    }
}
