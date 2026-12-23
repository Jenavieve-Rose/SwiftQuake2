// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Server

@Suite("The commands about maps")
@ServerActor
struct MapCommandTests {
    /// The client.
    private var client = TestClient(1)

    @Test("B-6.3 and B-6.14: a map that can't be played leaves the running game alone")
    mutating func refusals() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        let long = String(repeating: "x", count: 100)
        let lines: [(OperatorCommand, String, String)] = [
            (.map, "map room twice", "USAGE: map <map>\n"),
            (.map, "map nowhere", "Can't find maps/nowhere.bsp\n"),
            (.map, "map \(long)", "The name of the map is too long.\n"),
            (.gameMap, "gamemap \(long)", "The name of the map is too long.\n"),
        ]
        for (command, line, answer) in lines {
            #expect(try await room.run(command, line) == answer)
            #expect(room.server.phase == .playing)
            #expect(room.server.engine.clients[0].phase == .spawned)
        }
    }

    @Test("B-6.23: the parts of a map's name", arguments: ["*base2$bunk1+base3", "base2$bunk1+base3"])
    func parts(text: String) {
        let map = MapString(text)
        #expect(map.level == "base2")
        #expect(map.spawnPoint == "bunk1")
        #expect(map.nextLevel == "base3")
        #expect(map.phase == .playing)
        #expect(MapString("victory.pcx").phase == .picture)
        #expect(MapString("demo1.dm2").phase == .demo)
        #expect(MapString("idlog.cin").phase == .cinematic)
    }

    @Test("Players go along to the next map")
    mutating func nextMap() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        client.forget()
        try await room.run(.gameMap, "gamemap *next")
        #expect(room.server.levelName == "next")
        #expect(room.server.engine.clients[0].phase == .connected)
        for datagram in room.transport.takeSent() where datagram.sender == client.address {
            try client.hear(datagram.packet)
        }
        client.type("new")
        try await room.settle(&client)
        #expect(client.messages.contains(.commands("changing\n")))
        #expect(client.messages.contains(.commands("reconnect\n")))
    }
}

@Suite("The operator's other commands")
@ServerActor
struct OperatorTests {
    /// The client.
    private var client = TestClient(1)

    @Test("A player is listed, spoken to and kicked")
    mutating func players() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        client.forget()
        #expect(try await room.run(.status, "status").contains("Player1"))
        #expect(try await room.run(.dumpUser, "dumpuser 0").contains("10.0.0.1:27901"))
        #expect(try await room.run(.kick, "kick 9") == "Bad client slot: 9\n")
        try await room.run(.say, "say hello")
        try await room.run(.kick, "kick Player1")
        try await room.step(&client)
        #expect(client.prints == ["console: hello\n", "Player1 was kicked\n", "You were kicked from the game\n"])
        #expect(client.messages.contains(.disconnect))
        #expect(room.server.game?.leaveCount == 1)
    }

    @Test("B-6.12: a recording has room for a frame of any size")
    func recording() async throws {
        let room = try await TestRoom()
        var client = client
        try await room.enter(&client)
        try await room.run(.serverRecord, "serverrecord test")
        for _ in 0..<4 {
            room.server.engine.send(
                .layout(String(repeating: "x", count: 900)), to: .withinSight(of: TestRoom.otherHalf),
                isReliable: false)
        }
        try await room.step(&client)
        #expect(try await room.run(.serverStop, "serverstop") == "Recording completed.\n")
        let file = try #require(
            FileManager.default.enumerator(at: room.folder.location("own"), includingPropertiesForKeys: nil)?
                .compactMap { $0 as? URL }.first { $0.pathExtension == "dm2" })
        let bytes = [UInt8](try Data(contentsOf: file))
        let first = bytes.prefix(4).reversed().reduce(0) { $0 << 8 | Int($1) }
        let second = bytes.dropFirst(4 + first).prefix(4).reversed().reduce(0) { $0 << 8 | Int($1) }
        #expect(second > 3600)
        #expect(bytes.count == 8 + first + second)
    }
}

@Suite("Movements")
@ServerActor
struct MovementCommandTests {
    /// The client.
    private var client = TestClient(1)

    @Test("B-6.13 and T6.5: a new player can move at once, but not for longer than 1.8 seconds")
    mutating func allowance() async throws {
        let room = try await TestRoom(["sv_enforcetime": "1"])
        try await room.enter(&client)
        room.server.engine.clients[0].commandTime = ServerClient.commandTimeAllowance
        for _ in 0..<12 { client.move(for: 200) }
        try await room.step(&client)
        #expect(room.server.game?.movements.count == 9)
    }
}

@Suite("Shown demos")
@ServerActor
struct DemoServerTests {
    @Test("B-6.16: a message of an impossible length ends the demo")
    func damaged() async throws {
        #expect(DemoReader([1, 0, 0, 0, 6]).items == [.message([6]), .end])
        #expect(DemoReader([0xFF, 0xFF, 0xFF, 0xFF]).items == [.end])
        #expect(DemoReader([0xFE, 0xFF, 0xFF, 0xFF]).items == [.damaged(length: -2)])
        #expect(DemoReader([0, 1, 0]).items == [.end])
        let room = try await TestRoom(demo: [0xFE, 0xFF, 0xFF, 0xFF])
        try await room.run(.demoMap, "demomap test.dm2")
        #expect(room.server.phase == .demo)
        try room.server.openDemo()
        #expect(try room.server.nextDemoMessage() == nil)
        #expect(room.server.takeOutput().contains("The demo has a message of -2 bytes and ends here.\n"))
    }
}

extension DemoReader {
    /// Everything up to the end.
    fileprivate var items: [Item] {
        var reader = self
        var items: [Item] = []
        while true {
            let item = reader.next()
            items.append(item)
            guard case .message = item else { return items }
        }
    }
}

@Suite("Starting a game")
@ServerActor
struct SpawnTests {
    @Test("B-6.17: there are never more than 1,024 entities")
    func entityLimit() async throws {
        let room = try await TestRoom()
        room.server.engine.entityCount = 5000
        #expect(room.server.engine.entityCount == 1024)
        room.server.engine.entityCount = -5
        #expect(room.server.engine.entityCount == 1)
    }

    @Test(
        "B-6.18: the number of players is a whole one in id's range",
        arguments: [("2.5", 2), ("0", 8), ("1", 8), ("32", 32), ("1000", 256)])
    func playerLimit(text: String, count: Int) async throws {
        let room = try await TestRoom(["maxclients": text])
        #expect(room.server.engine.clients.count == count)
        #expect(room.server.variables["maxclients"]?.value == Float(count))
    }

    @Test(
        "Two to four can play together, and one without a kind of game",
        arguments: [("1", "1", 4), ("1", "2", 2), ("1", "4", 4), ("1", "5", 4), ("0", "8", 1)])
    func playersTogether(cooperative: String, text: String, count: Int) async throws {
        let room = try await TestRoom(["deathmatch": "0", "coop": cooperative, "maxclients": text])
        #expect(room.server.engine.clients.count == count)
    }
}
