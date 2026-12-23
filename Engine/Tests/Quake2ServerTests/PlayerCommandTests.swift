// SPDX-License-Identifier: GPL-2.0-or-later
// Tests of id's game/g_cmds.c and g_svcmds.c.
import Quake2Commands
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// What players and the operator may type (T8.6 and A8.1).
@Suite("What players and the operator type")
@ServerActor
struct PlayerCommandTests {
    /// The variables of a deathmatch that shows on the console what everyone is told.
    private static let deathmatch = ["deathmatch": "1", "maxclients": "4", "dedicated": "1"]

    /// Starts a deathmatch with one player in it.
    ///
    /// - Parameter settings: More variables.
    /// - Returns: The room and the player.
    /// - Throws: An error if the game doesn't start.
    private func roomWithPlayer(_ settings: [String: String] = [:]) async throws -> (GameRoom, EntityNumber) {
        let room = try await GameRoom(
            entities: [GameRoom.start(at: 32, "info_player_deathmatch")],
            settings: Self.deathmatch.merging(settings) { $1 })
        let player = try room.enter()
        try await room.run(frames: 5)
        _ = room.console
        return (room, player)
    }

    // MARK: Chat

    @Test("B-8.3: a text with only one quotation mark is said without it")
    func loneQuotationMark() async throws {
        let (room, player) = try await roomWithPlayer()
        try room.type("say \"", by: player)
        #expect(room.console == "Visitor: \n")
        try room.type("say \"hello there\"", by: player)
        #expect(room.console == "Visitor: hello there\n")
    }

    @Test("A long text is cut to 150 letters")
    func longText() async throws {
        let (room, player) = try await roomWithPlayer()
        try room.type("say " + String(repeating: "x", count: 900), by: player)
        #expect(room.console.count == 151)
    }

    @Test(
        "B-8.3: who talks too much must wait, and limits out of range count as 1 or 10",
        arguments: [
            ("4", 4), ("40", 10), ("-3", 1),
        ])
    func flood(limit: String, allowed: Int) async throws {
        let (room, player) = try await roomWithPlayer(["flood_msgs": limit, "flood_persecond": "4"])
        for _ in 0..<allowed { try room.type("say x", by: player) }
        #expect(room.console == String(repeating: "Visitor: x\n", count: allowed))
        let answer = try room.type("say x", by: player)
        #expect(answer.contains("Flood protection:  You can't talk for 10 seconds."))
        #expect(try room.type("say x", by: player).contains("You can't talk for 10 more seconds"))
        #expect(room.console.isEmpty)
        try await room.run(frames: 101)
        _ = room.console
        try room.type("say x", by: player)
        #expect(room.console == "Visitor: x\n")
    }

    @Test("With flood_msgs 0 everyone may talk without end")
    func noFloodControl() async throws {
        let (room, player) = try await roomWithPlayer(["flood_msgs": "0"])
        for _ in 0..<50 { try room.type("say x", by: player) }
        #expect(room.console == String(repeating: "Visitor: x\n", count: 50))
    }

    // MARK: Items

    @Test("B-8.1: an item that the rules leave out isn't given")
    func forbiddenItem() async throws {
        let (room, player) = try await roomWithPlayer(["cheats": "1", "dmflags": "2048"])
        let armor = try #require(room.world.items.index(named: "Combat Armor"))
        try room.type("give Combat Armor", by: player)
        #expect(room.world[player: player]?.belongings[armor] == 0)
        try room.type("give Shotgun", by: player)
        let shotgun = try #require(room.world.items.index(named: "Shotgun"))
        #expect(room.world[player: player]?.belongings[shotgun] == 1)
    }

    @Test("B-8.4: the item before the first is the last one", arguments: ["invprev", "invprevw", "invprevp"])
    func previousItem(command: String) async throws {
        let (room, player) = try await roomWithPlayer()
        try room.change { world, _ in world[player: player]?.belongings.selectedItem = nil }
        try room.type(command, by: player)
        let blaster = room.world.items.index(named: "Blaster")
        #expect(room.world[player: player]?.belongings.selectedItem == (command == "invprevp" ? nil : blaster))
    }

    // MARK: Hostile players

    @Test("A8.1: 20,000 senseless commands neither stop the game nor break its numbers")
    func senselessCommands() async throws {
        let (room, player) = try await roomWithPlayer(["cheats": "1", "flood_msgs": "0"])
        try room.enter(2)
        var generator = SeededGenerator(seed: 0x8A00)
        let words = [
            "say", "say_team", "give", "use", "drop", "invuse", "invdrop", "invnext", "invprev", "invnextw", "invprevw",
            "invnextp", "invprevp", "weapnext", "weapprev", "weaplast", "inven", "score", "help", "putaway", "wave",
            "players", "playerlist", "god", "notarget", "noclip", "kill",
        ]
        let edges = ["-2147483648", "-1", "0", "1", "255", "256", "2147483647", "99999999999", "1e30", "nan", "\""]
        let names = room.world.items.indices.map { room.world.items[$0].name } + ["all", "health", "weapons", ""]
        for step in 0..<20_000 {
            let bytes = (0..<generator.number(below: 300)).map { _ in UInt8(1 + generator.number(below: 255)) }
            let noise = String(latin1: bytes)
            let rest = [edges, names, [noise]][generator.number(below: 3)]
            let word = generator.number(below: 20) == 0 ? noise : words[generator.number(below: words.count)]
            let text = rest[generator.number(below: rest.count)]
            try room.type("\(word) \(text) \(edges[generator.number(below: edges.count)])", by: player)
            if step % 50 == 0 { try await room.run() }
            _ = room.console
            _ = room.server.takeRequests()
        }
        #expect(room.server.phase == .playing)
        #expect(room.server.engine.takeFailure() == nil)
    }

    @Test("A8.1: names and other settings of any kind are cut and kept apart")
    func senselessSettings() async throws {
        let (room, player) = try await roomWithPlayer()
        var generator = SeededGenerator(seed: 0x8A01)
        for _ in 0..<2000 {
            let bytes = (0..<generator.number(below: 500)).map { _ in UInt8(1 + generator.number(below: 255)) }
            var settings = InfoString(text: #"\name\"# + String(latin1: bytes))
            try room.change { world, engine in world.takeOver(&settings, of: player, in: &engine) }
            let name = try #require(room.world[player: player]?.belongings.name)
            #expect(name.unicodeScalars.count <= 15)
        }
        #expect(room.server.engine.takeFailure() == nil)
    }

    // MARK: The operator

    @Test(
        "B-8.6: what isn't an address is no filter",
        arguments: [
            "999.300.1.1", "256", "1.2.3.256", "12345678901.2", "x", "", "1..2", "0001",
        ])
    func badAddress(text: String) { #expect(AddressFilter(text) == nil) }

    @Test("Addresses can be listed, saved, refused and removed")
    func addresses() async throws {
        let (room, _) = try await roomWithPlayer()
        for text in [
            "addip 10.0.3", "addip 999.1.1.1", "addip 255.255.255.255", "removeip 1.1.1.1", "listip", "writeip",
        ] {
            try await room.server.run(.game, CommandLine("sv \(text)"))
        }
        let expected = """
            Bad filter address: 999.1.1.1
            Didn't find 1.1.1.1.
            Filter list:
             10.  0.  3.  0
            255.255.255.255
            Writing baseq2/listip.cfg.

            """
        #expect(room.console == expected)
        let saved = room.server.takeRequests().compactMap { request in
            if case .writeAddressList(let list) = request { list } else { nil }
        }
        #expect(saved == ["set filterban 1\nsv addip 10.0.3.0\nsv addip 255.255.255.255\n"])
        // A 0 in a filter stands for any number.
        #expect(try isRefused("10.9.3.7:27901", in: room))
        #expect(try !isRefused("10.0.1.7:27901", in: room))
        room.server.variables.set("filterban", to: "0")
        #expect(try !isRefused("10.0.3.7:27901", in: room), "now only those who are listed may join")
        #expect(try isRefused("10.0.1.7:27901", in: room))
    }

    /// Returns whether a third player from an address is turned away.
    ///
    /// - Parameters:
    ///   - address: The address and the port.
    ///   - room: The room.
    /// - Returns: `true` if the game says "Banned."
    /// - Throws: An error if there is no game.
    private func isRefused(_ address: String, in room: GameRoom) throws -> Bool {
        let player = try #require(EntityNumber(3))
        return try room.change { world, engine in
            var settings = InfoString(text: #"\name\Third\ip\"# + address)
            return !world.connect(player, settings: &settings, in: &engine) && settings["rejmsg"] == "Banned."
        }
    }

    @Test("The server's settings say which passwords are needed (3.20)")
    func neededPasswords() async throws {
        let (room, _) = try await roomWithPlayer()
        for (name, value, needed) in [
            ("password", "x", "1"), ("spectator_password", "y", "3"), ("password", "None", "2"),
            ("spectator_password", "", "0"),
        ] {
            room.server.variables.set(name, to: value)
            try await room.run()
            #expect(room.server.variables["needpass"]?.text == needed)
        }
    }
}
