// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Server

@Suite("Entering a map")
@ServerActor
struct SignOnTests {
    /// The client.
    private var client = TestClient(1)

    @Test("The texts and baselines come in pieces, each asking for the next")
    mutating func pieces() async throws {
        let room = try await TestRoom()
        try await room.join(&client)
        client.type("new")
        try await room.step(&client)
        guard case .serverData(let data) = client.messages.first else {
            Issue.record("the server's data comes first")
            return
        }
        #expect(data.mapName == "room")
        #expect(data.playerIndex == 0)
        for _ in 0..<20 {
            let commands = client.messages.compactMap { if case .commands(let text) = $0 { text } else { nil } }
            guard let next = commands.last, next.hasPrefix("cmd ") else { break }
            client.forget()
            client.type(String(next.dropFirst(4)))
            try await room.step(&client)
        }
        #expect(client.messages.contains(.commands("precache \(room.server.spawnCount)\n")))
    }

    @Test("B-6.1: a start that no list has is ignored", arguments: ["configstrings", "baselines"])
    mutating func impossibleStart(request: String) async throws {
        let room = try await TestRoom()
        try await room.join(&client)
        client.forget()
        for start in [-1, 100_000] {
            client.type("\(request) \(room.server.spawnCount) \(start)")
            try await room.settle(&client)
            #expect(room.server.takeOutput().contains("\(request) \(start) not valid, ignored\n"))
        }
        #expect(client.messages.isEmpty)
    }

    @Test("B-6.5 and B-6.6: a player enters once, and has no commands before")
    mutating func entering() async throws {
        let room = try await TestRoom()
        try await room.join(&client)
        client.type("use blaster")
        try await room.settle(&client)
        #expect(room.server.game?.lines == [])
        for _ in 0..<2 {
            client.type("begin \(room.server.spawnCount)")
            try await room.settle(&client)
        }
        #expect(room.server.game?.beginCount == 1)
        client.type("use blaster")
        try await room.settle(&client)
        #expect(room.server.game?.lines == ["use"])
    }

    @Test("T6.3: a text that is too long is cut, and the long one of the status bar isn't")
    func longTexts() async throws {
        let room = try await TestRoom()
        let long = String(repeating: "x", count: 5000)
        room.server.engine.setConfigString(.sky, to: long)
        room.server.engine.setConfigString(.statusBar, to: long)
        #expect(room.server.engine.configStrings[.sky].count == 63)
        #expect(room.server.engine.configStrings[.statusBar].count > 1023)
        #expect(room.server.engine.configStrings[.playerLimit] != long)
    }
}
