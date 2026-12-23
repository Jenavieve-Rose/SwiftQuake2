// SPDX-License-Identifier: GPL-2.0-or-later
// Tests of the trail that monsters follow: id's game/p_trail.c.
import Quake2Foundation
import Quake2Networking
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// Tests of the places where a player has been.
///
/// Monsters come with Phase 9, so no played run asks for a place yet.
@Suite("The trail of a player")
@ServerActor
struct PlayerTrailTests {
    /// A point in the room.
    private static let inside: SIMD3<Float> = [48, 32, 32]

    /// A point in the rock under the floor, which nobody in the room can see.
    private static let outside: SIMD3<Float> = [48, 32, -200]

    /// Makes a room with a player and a trail whose places are a second apart, the oldest at 1 second.
    ///
    /// - Parameter hidden: The positions of the places in the trail that can't be seen from the room.
    /// - Returns: The room and the player.
    /// - Throws: An error if the level doesn't start.
    private func makeTrail(hidden: Set<Int> = []) async throws -> (room: GameRoom, player: EntityNumber) {
        let room = try await GameRoom(entities: [GameRoom.start()], hasFloor: true)
        let player = try room.enter()
        try room.change { world, engine in
            try #require(world.level.trail.marks.count == PlayerTrail.length)
            for (index, reference) in world.level.trail.marks.enumerated() {
                let mark = try #require(engine.entity(reference))
                world[mark].timestamp = Float(index + 1)
                engine[mark].state.origin = hidden.contains(index) ? Self.outside : Self.inside
            }
        }
        return (room, player)
    }

    @Test(
        "The next place is the oldest since a time, or the oldest of all",
        arguments: [(0, 0), (3, 3), (7.5, 7), (9, 0)])
    func next(since time: Float, expected: Int) async throws {
        let (room, _) = try await makeTrail()
        let (found, mark) = try room.change { world, engine in
            (world.nextTrailMark(since: time, in: engine), engine.entity(world.level.trail.marks[expected]))
        }
        #expect(found != nil)
        #expect(found == mark)
    }

    @Test(
        "The first place is the one before if only that can be seen",
        arguments: [([], 3), ([3], 2), ([2, 3], 3)] as [(Set<Int>, Int)])
    func first(hidden: Set<Int>, expected: Int) async throws {
        let (room, player) = try await makeTrail(hidden: hidden)
        let (found, mark) = try room.change { world, engine in
            (world.firstTrailMark(for: player, since: 3, in: &engine), engine.entity(world.level.trail.marks[expected]))
        }
        #expect(found != nil)
        #expect(found == mark)
    }

    @Test("A new place takes the oldest one's, once the newest is out of sight", arguments: [true, false])
    func extend(outOfSight: Bool) async throws {
        let (room, player) = try await makeTrail(hidden: outOfSight ? [7] : [])
        try room.change { world, engine in
            engine[player].state.oldOrigin = [48, 64, 32]
            world.extendTrail(of: player, in: &engine)
            let mark = try #require(engine.entity(world.level.trail.marks[0]))
            let (head, origin, yaw) = (world.level.trail.head, engine[mark].state.origin, engine[mark].state.angles.y)
            #expect(head == (outOfSight ? 1 : 0))
            #expect(origin == (outOfSight ? [48, 64, 32] : Self.inside))
            if outOfSight { #expect(yaw == 90) }
        }
    }

    @Test("A deathmatch has no trail")
    func deathmatch() async throws {
        let room = try await GameRoom(
            entities: [GameRoom.start(at: 32, "info_player_deathmatch")], settings: ["deathmatch": "1"])
        #expect(room.world.level.trail.marks.isEmpty)
        #expect(room.world.level.trail.lastMark == nil)
    }
}
