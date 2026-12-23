// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Server

@Suite("Joining and leaving")
@ServerActor
struct ConnectionTests {
    /// The first client.
    private var client = TestClient(1)

    @Test("A request to join needs the right protocol, a challenge and a free place")
    mutating func refusals() async throws {
        let room = try await TestRoom(["maxclients": "2"])
        client.say("connect 33 1 0 \"\"\n")
        try await room.step(&client)
        #expect(client.asides == ["print\nServer is version 3.19.\n"])
        client.forget()
        client.askToJoin()
        try await room.step(&client)
        #expect(client.asides == ["print\nNo challenge for address.\n"])
        client.say("getchallenge\n")
        client.say("connect 34 1 -5 \"\"\n")
        try await room.step(&client)
        #expect(client.asides.last == "print\nBad challenge.\n")
        for number in 2...3 {
            var other = TestClient(UInt8(number))
            try await room.enter(&other)
        }
        client.forget()
        try await room.join(&client)
        #expect(client.asides.last == "print\nServer is full.\n")
    }

    @Test("T6.6: a player who falls silent is dropped, and the place is free later")
    mutating func timeout() async throws {
        let room = try await TestRoom(["timeout": "1", "zombietime": "1"])
        try await room.enter(&client)
        #expect(room.server.engine.clients[0].phase == .spawned)
        for _ in 0..<12 { try await room.step(&client) }
        #expect(room.server.game?.leaveCount == 1)
        #expect(room.server.engine.clients[0].phase == .free)
    }

    @Test("A player whose router picks another port plays on, and is answered there")
    mutating func translatedPort() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        client.address = NetAddress(host: client.address.host, port: 40000)
        client.forget()
        try await room.settle(&client)
        #expect(!client.frames.isEmpty)
        #expect(room.server.engine.clients.count { $0.phase == .spawned } == 1)
    }

    @Test("B-6.7: after a change of map a player can join again at once")
    mutating func joinTime() async throws {
        let room = try await TestRoom(["sv_reconnect_limit": "3"])
        for _ in 0..<50 { try await room.step(&client) }
        try await room.enter(&client)
        try await room.run(.gameMap, "gamemap next")
        for _ in 0..<31 { try await room.step(&client) }
        client.forget()
        try await room.join(&client)
        #expect(client.asides.last == "client_connect")
    }

    @Test("B-6.8: a reconnect keeps the body if it is accepted, and removes it if not")
    mutating func refusedReconnect() async throws {
        let room = try await TestRoom(["sv_reconnect_limit": "0"])
        try await room.enter(&client)
        try await room.enter(&client)
        #expect(room.server.game?.leaveCount == 0)
        room.server.variables.set("password", to: "secret")
        try await room.join(&client)
        #expect(client.asides.last == "print\nGo away.\nConnection refused.\n")
        #expect(room.server.game?.leaveCount == 1)
        #expect(room.server.engine.clients[0].phase == .free)
    }

    @Test("B-6.24: the body goes too when its player leaves before entering again", arguments: ["refused", "left"])
    mutating func bodyWithoutPlayer(how: String) async throws {
        let room = try await TestRoom(["sv_reconnect_limit": "0"])
        try await room.enter(&client)
        try await room.join(&client)
        #expect(room.server.engine.clients[0].phase == .connected)
        #expect(room.server.game?.leaveCount == 0)
        if how == "refused" {
            room.server.variables.set("password", to: "secret")
            try await room.join(&client)
        } else {
            client.type("disconnect")
            try await room.step(&client)
        }
        #expect(room.server.game?.leaveCount == 1)
        #expect(!room.server.engine[room.server.engine.clients[0].entity].isInUse)
    }

    @Test(
        "B-6.25: no player can hide the address from the game",
        arguments: ["\\ip\\1.2.3.4\\ip\\5.6.7.8", "\\ip\\\\ip\\5.6.7.8", "\\ip"])
    mutating func hiddenAddress(settings: String) async throws {
        let room = try await TestRoom(["banned": client.address.text])
        try await room.join(&client, settings: settings)
        #expect(client.asides.last?.hasSuffix("Connection refused.\n") == true)
        #expect(room.server.engine.clients[0].phase == .free)
    }

    @Test("B-6.25: a change of the settings keeps the real address")
    mutating func changedSettings() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        client.send(.userInfo("\\name\\New\\ip\\1.2.3.4"))
        try await room.step(&client)
        #expect(room.server.game?.userInfo["name"] == "New")
        #expect(room.server.game?.userInfo["ip"] == client.address.text)
        client.send(.userInfo("\\name\\Newer\\ip\\1.2.3.4\\ip\\5.6.7.8"))
        try await room.step(&client)
        #expect(room.server.game?.userInfo["name"] == "New", "settings with two addresses are left out")
    }

    @Test("B-6.19: a name can't forge a line of the console")
    mutating func names() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        client.send(.userInfo("\\name\\A\u{8A}B\u{A2}C"))
        try await room.step(&client)
        #expect(room.server.engine.clients[0].name == "ABC")
    }
}
