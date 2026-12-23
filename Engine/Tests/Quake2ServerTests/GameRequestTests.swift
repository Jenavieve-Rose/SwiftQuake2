// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Server

@Suite("What the game prints")
@ServerActor
struct GamePrintTests {
    /// The client.
    private var client = TestClient(1)

    @Test("B-6.2: a text is cut to 1,023 characters")
    mutating func longText() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        client.forget()
        let player = room.server.engine.clients[0].entity
        room.server.engine.send(
            .centerPrint(String(repeating: "x", count: 5000)), toPlayer: player, isReliable: true)
        try await room.step(&client)
        #expect(client.messages.contains(.centerPrint(String(repeating: "x", count: 1023))))
    }

    @Test("B-6.15: a message to something that isn't a player is thrown away")
    mutating func noPlayer() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        client.forget()
        let thing = try #require(EntityNumber(20))
        room.server.engine.send(.layout("lost"), toPlayer: thing, isReliable: true)
        room.server.engine.send(.commands("kept"), to: .everyone, isReliable: true)
        try await room.step(&client)
        #expect(!client.messages.contains(.layout("lost")))
        #expect(client.messages.contains(.commands("kept")))
        room.server.engine.print("nobody", to: thing, level: .high)
        #expect(room.server.engine.takeFailure() != nil)
    }
}

@Suite("Sounds")
@ServerActor
struct SoundTests {
    /// The client.
    private var client = TestClient(1)

    @Test("B-6.9 and B-6.10: numbers out of range are brought into it")
    mutating func ranges() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        client.forget()
        _ = room.server.takeOutput()
        let player = room.server.engine.clients[0].entity
        var request = SoundRequest(SoundIndex(rawValue: 1), of: player, on: .weapon)
        request.volume = 3
        request.attenuation = 4
        request.delay = 1
        room.server.engine.play(request)
        try await room.step(&client)
        let sound = try #require(client.sounds.first)
        #expect(sound.volume == nil, "the loudest is the usual one, which isn't sent")
        #expect(sound.attenuation == 255.0 / 64)
        #expect(sound.delay == 255 || sound.delay == 254)
        let output = room.server.takeOutput()
        #expect(output.contains("SV_StartSound: volume = 3"))
        #expect(output.contains("SV_StartSound: timeofs = 1"))
    }

    @Test("B-6.11: a reliable sound for everyone is reliable")
    mutating func reliable() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        let player = room.server.engine.clients[0].entity
        room.server.engine.play(
            SoundRequest(SoundIndex(rawValue: 1), of: player, on: [.reliable, .toEveryone]))
        #expect(!room.server.engine.clients[0].channel.reliable.bytes.isEmpty)
        #expect(room.server.engine.clients[0].datagram.bytes.isEmpty)
    }
}

@Suite("Messages for those nearby")
@ServerActor
struct MulticastTests {
    /// The client.
    private var client = TestClient(1)

    /// With `map_noareas 1` only the clusters decide; otherwise the area of the rock would already stop everything.
    @Test("Sight and hearing decide, and B-6.20: nothing gets into or out of solid rock", arguments: ["0", "1"])
    mutating func senses(ignoringAreas: String) async throws {
        let room = try await TestRoom(["map_noareas": ignoringAreas])
        try await room.enter(&client)
        let audiences: [(Audience, Bool)] = [
            (.withinSight(of: TestRoom.start), true), (.withinSight(of: TestRoom.otherHalf), false),
            (.withinHearing(of: TestRoom.otherHalf), true), (.withinHearing(of: TestRoom.rock), false),
            (.everyone, true),
        ]
        for (audience, isHeard) in audiences {
            client.forget()
            room.server.engine.send(.layout("x"), to: audience, isReliable: false)
            try await room.step(&client)
            #expect(client.messages.contains(.layout("x")) == isHeard, "\(audience)")
        }
        room.server.engine[room.server.engine.clients[0].entity].state.origin = TestRoom.rock
        client.forget()
        room.server.engine.send(.layout("x"), to: .withinSight(of: TestRoom.start), isReliable: false)
        try await room.step(&client)
        #expect(!client.messages.contains(.layout("x")))
        for sense in [BSPVisibility.Sense.sight, .hearing] {
            #expect(room.server.engine.isNoticeable(TestRoom.start, from: TestRoom.start, by: sense))
            #expect(!room.server.engine.isNoticeable(TestRoom.start, from: TestRoom.rock, by: sense))
            #expect(!room.server.engine.isNoticeable(TestRoom.rock, from: TestRoom.start, by: sense))
        }
    }
}
