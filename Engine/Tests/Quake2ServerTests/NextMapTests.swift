// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// The names of next maps, which come from other people's files and go into console commands (bug B-9.24).
@Suite("Names of next maps")
@ServerActor
struct NextMapTests {
    @Test("B-9.24: an exit whose map would run commands is refused", arguments: ["room\\nquit", "a;quit", "\\n"])
    func hostileExit(map: String) async throws {
        let room = try await GameRoom(entities: [["classname": "target_changelevel", "map": map], GameRoom.start()])
        let player = try room.enter()
        let exit = try #require(room.entity(ofClass: "target_changelevel"))
        _ = room.server.takeRequests()
        try room.change { world, engine in try world.use(exit, by: player, activator: player, in: &engine) }
        try await room.run(frames: 3)
        #expect(room.console.contains("is refused, because it could run commands"))
        #expect(room.world.level.intermissionStart == 0)
        for case .run(let text) in room.server.takeRequests() { Issue.record("\(text) would run") }
    }

    @Test("B-9.24: a deathmatch that ends on such a map begins again where it is")
    func hostileDeathmatch() async throws {
        let room = try await GameRoom(
            entities: [GameRoom.start()], world: ["nextmap": "x\\nquit"], settings: ["deathmatch": "1"])
        try room.change { world, engine in try world.beginIntermission(to: "x\nquit", in: &engine) }
        #expect(room.world.level.exitMap == "room")
    }

    @Test("B-9.24: the server refuses such a name too")
    func hostileCommand() async throws {
        let room = try await GameRoom()
        try await room.server.changeLevel(to: "room+x\nquit", isAttractLoop: false)
        #expect(room.server.variables["nextserver"]?.text == "")
        #expect(room.console.contains("is refused"))
    }

    @Test("Names of retail maps are good", arguments: ["*eou1_.cin+*bunk1$start", "base2$base1", "victory.pcx"])
    func goodNames(name: String) { #expect(name.isMapCommand) }
}
