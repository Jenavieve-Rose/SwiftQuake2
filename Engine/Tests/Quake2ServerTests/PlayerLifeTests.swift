// SPDX-License-Identifier: GPL-2.0-or-later
// Tests of joining, dying and changing the level: id's game/p_client.c.
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Testing

@testable import Quake2Server

/// Tests of a player's life that need no retail data.
@Suite("The players' lives")
@ServerActor
struct PlayerLifeTests {
    @Test("A player takes health, cheats and score into the next level", arguments: ["0", "1"])
    func levelChange(cooperative: String) async throws {
        let room = try await GameRoom(
            entities: [GameRoom.start()], settings: ["coop": cooperative, "maxclients": cooperative == "1" ? "4" : "1"])
        let player = try room.enter()
        try room.change { world, _ in
            world[player].health = 37
            world[player].flags.insert(.noTarget)
            world[player: player]?.visit.score = 5
        }
        try await room.server.run(.gameMap, CommandLine("gamemap *room"))
        try room.enter()
        #expect(room.world[player].health == 37)
        #expect(room.world[player].flags.contains(.noTarget))
        #expect(room.world[player: player]?.visit.score == (cooperative == "1" ? 5 : 0))
    }
}
