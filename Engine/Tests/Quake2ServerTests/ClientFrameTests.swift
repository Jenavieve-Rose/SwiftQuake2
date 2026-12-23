// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Server

@Suite("What a player is told of")
@ServerActor
struct ClientFrameTests {
    /// The client.
    private var client = TestClient(1)

    /// Puts a thing into the map.
    ///
    /// - Parameters:
    ///   - index: Its place.
    ///   - origin: Where it is.
    ///   - room: The server.
    /// - Returns: The thing.
    /// - Throws: An error if there is no such place.
    private func add(_ index: Int, at origin: SIMD3<Float>, to room: TestRoom) throws -> EntityNumber {
        let number = try #require(EntityNumber(index))
        room.server.engine[number].isInUse = true
        room.server.engine[number].state.origin = origin
        return number
    }

    @Test("B-6.26: a hum is heard around the corner, unless the retail rule is wanted", arguments: [true, false])
    mutating func hums(isAudible: Bool) async throws {
        let room = try await TestRoom(isAudible ? [:] : ["sv_audiblesounds": "0"])
        try await room.enter(&client)
        let near = try add(10, at: TestRoom.start, to: room)
        let far = try add(11, at: TestRoom.otherHalf, to: room)
        let machine = try add(12, at: TestRoom.otherHalf, to: room)
        for number in [near, far, machine] {
            room.server.engine[number].state.sound = SoundIndex(rawValue: 1)
        }
        room.server.engine[machine].state.model = ModelIndex(rawValue: 2)
        for number in [near, far, machine] { room.server.engine.link(number) }
        client.forget()
        try await room.step(&client)
        let told = try #require(client.frames.last).entities.map(\.number)
        #expect(told.contains(near))
        #expect(told.contains(far) == isAudible)
        #expect(!told.contains(machine), "what has a model must be seen")
    }

    @Test("B-6.22: a frame that doesn't fit is left out whole")
    mutating func hugeFrame() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        room.server.engine.entityCount = 400
        for index in 20..<400 {
            let number = try add(index, at: TestRoom.start, to: room)
            room.server.engine[number].state.model = ModelIndex(rawValue: 2)
            room.server.engine.link(number)
        }
        client.forget()
        _ = room.server.takeOutput()
        try await room.step(&client)
        #expect(client.frames.isEmpty)
        #expect(room.server.takeOutput().contains("WARNING: msg overflowed for Player1\n"))
    }

    @Test("B-6.21: a player's old frames are kept whole, however much the others see")
    mutating func oldFrames() async throws {
        let room = try await TestRoom()
        try await room.enter(&client)
        let number = try add(10, at: TestRoom.start, to: room)
        room.server.engine[number].state.model = ModelIndex(rawValue: 2)
        room.server.engine.link(number)
        try await room.step(&client)
        let frame = Int(room.server.frameNumber) & ClientFrame.mask
        let kept = room.server.engine.clients[0].frames[frame].entities
        #expect(kept.map(\.number).contains(number))
        for _ in 0..<12 {
            room.server.engine[number].state.frame += 1
            try await room.step(&client)
        }
        #expect(room.server.engine.clients[0].frames[frame].entities == kept)
    }
}
