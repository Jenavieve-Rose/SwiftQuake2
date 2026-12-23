// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Collision
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Server

@Suite("Players who want to break the server")
@ServerActor
struct HostileClientTests {
    /// Numbers at the edges of what a message can hold.
    private static let edges: [Int32] = [.min, .min + 1, -32768, -1, 0, 1, 15, 16, 1023, 1024, 2080, .max - 1, .max]

    /// The source of every chance.
    private var generator = SeededGenerator(seed: 0x6A00)

    /// The client.
    private var client = TestClient(1)

    @Test("5,000 packets with impossible numbers, texts and bytes neither stop the server nor end the level")
    mutating func attacks() async throws {
        let room = try await TestRoom(["sv_reconnect_limit": "0", "timeout": "5"])
        var entered = 0
        for _ in 0..<5000 {
            if room.server.engine.clients.first?.phase != .spawned, generator.number(below: 4) == 0 {
                client = TestClient(1)
                try await room.enter(&client)
                entered += 1
            }
            attack(on: room)
            try await room.step(&client, Int32(generator.number(below: 200)))
            client.forget()
            _ = room.server.takeOutput()
            _ = room.server.takeRequests()
        }
        #expect(entered > 50, "the server drops those who send nonsense")
        #expect(room.server.phase == .playing)
        let isIn = room.server.engine.clients[0].hasBody
        #expect(room.server.game.map { $0.beginCount - $0.leaveCount } == (isIn ? 1 : 0), "no body is left behind")
    }

    /// Sends one harmful packet.
    ///
    /// - Parameter room: The server.
    private mutating func attack(on room: TestRoom) {
        switch generator.number(below: 8) {
        case 0: client.say(randomText())
        case 1:
            let words = ["connect", "info", "getchallenge", "rcon", "status", "connect 34"]
            client.say("\(pick(words)) \(pick(Self.edges)) \(pick(Self.edges)) \(pick(Self.edges)) \"\(randomText())\"")
        case 2:
            let words = ["configstrings", "baselines", "begin", "nextserver", "download", "new", "nextdl"]
            let count = generator.number(below: 2) == 0 ? room.server.spawnCount : pick(Self.edges)
            client.type("\(pick(words)) \(count) \(pick(Self.edges))")
        case 3: client.type(randomText())
        case 4: client.send(.userInfo("\\rate\\\(pick(Self.edges))\\msg\\\(pick(Self.edges))\(randomText())"))
        case 5:
            room.transport.deliver(
                (0..<generator.number(below: 1500)).map { _ in UInt8(generator.number(below: 256)) },
                from: client.address)
        case 6: client.transmit((0..<generator.number(below: 60)).map { _ in UInt8(generator.number(below: 8)) })
        default:
            var command = UserCommand()
            command.milliseconds = 255
            command.forward = .min
            command.side = .max
            command.angles = SIMD3(.min, .max, .min)
            client.move(by: command, lastFrame: pick(Self.edges))
        }
    }

    /// Returns one of some values.
    ///
    /// - Parameter values: The values, at least one.
    /// - Returns: The value.
    private mutating func pick<Value>(_ values: [Value]) -> Value {
        values[generator.number(below: values.count)]
    }

    /// Returns a text of any characters.
    ///
    /// - Returns: The text, up to 700 characters long.
    private mutating func randomText() -> String {
        String(latin1: (0..<generator.number(below: 700)).map { _ in UInt8(1 + generator.number(below: 255)) })
    }
}
