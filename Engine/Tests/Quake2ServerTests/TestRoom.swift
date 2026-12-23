// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport

@testable import Quake2Server

/// A server with a ``QuietGame`` on a map of two halves, which can hear but not see each other.
///
/// ```swift
/// let room = try await TestRoom()
/// var client = TestClient(1)
/// try await room.enter(&client)
/// ```
@ServerActor
final class TestRoom {
    /// Where a player stands: in the first half.
    nonisolated static let start = SIMD3<Float>(16, 32, 32)

    /// A point in the other half.
    nonisolated static let otherHalf = SIMD3<Float>(48, 32, 32)

    /// A point in solid rock.
    nonisolated static let rock = SIMD3<Float>(16, 32, -32)

    /// The server.
    let server: GameServer<QuietGame>

    /// The server's end of the line.
    let transport = ScriptedTransport()

    /// The folder with the map, and one to write into.
    let folder: TemporaryFolder

    /// The host's clock.
    private var clock: Int32 = 0

    /// Starts the map `room` in a deathmatch.
    ///
    /// - Parameters:
    ///   - settings: Console variables that are set before.
    ///   - demo: The bytes of the demo `test.dm2`.
    /// - Throws: An error if the server doesn't start.
    init(_ settings: [String: String] = [:], demo: [UInt8] = []) async throws {
        folder = try TemporaryFolder()
        var archive = PAKBuilder()
        for name in ["room", "next"] { archive.add("maps/\(name).bsp", String(latin1: Self.map.bytes)) }
        archive.add("demos/test.dm2", String(latin1: demo))
        try folder.write(archive.bytes, to: "data/baseq2/pak0.pak")
        try folder.write("", to: "own/readme.txt")
        let folders = try GameFolders(data: folder.location("data"), writeRoot: folder.location("own"))
        server = GameServer(files: try GameFileSystem(folders), transport: transport) { QuietGame() }
        let all = ["deathmatch": "1", "maxclients": "4"].merging(settings) { $1 }
        for (name, value) in all { server.variables.set(name, to: value) }
        try await run(.map, "map room")
    }

    /// The map: the room of `BSPBuilder`, with a wall that only sound gets through.
    private static var map: BSPBuilder {
        var builder = BSPBuilder()
        var plane = ByteBuilder()
        plane.append(floats: [1, 0, 0, 32])
        plane.append(Int32(0))
        builder.lumps[1] += plane.bytes
        var node = ByteBuilder()
        node.append(integers: [1, -3, -2])
        node.append(shorts: [0, 0, 0, 64, 64, 64, 0, 0])
        builder.lumps[4] += node.bytes
        builder.put(Int32(1), in: 4, at: 4)
        let leafSize = 28
        builder.lumps[8] += builder.lumps[8].suffix(leafSize)
        builder.put(Int16(1), in: 8, at: 2 * leafSize + 4)
        var visibility = ByteBuilder()
        visibility.append(integers: [2, 20, 22, 21, 22])
        visibility.append(bytes: [1, 2, 3])
        builder.lumps[3] = visibility.bytes
        return builder
    }

    /// Types a command at the server's console.
    ///
    /// - Parameters:
    ///   - command: The command.
    ///   - text: The whole line.
    /// - Returns: What the console shows.
    /// - Throws: An error if the level ends.
    @discardableResult
    func run(_ command: OperatorCommand, _ text: String) async throws -> String {
        _ = server.takeOutput()
        try await server.run(command, CommandLine(text))
        return server.takeOutput()
    }

    /// Lets time pass, and gives a client what the server sent to it.
    ///
    /// - Parameters:
    ///   - client: The client.
    ///   - milliseconds: How much time.
    /// - Throws: An error if the level ends.
    func step(_ client: inout TestClient, _ milliseconds: Int32 = 100) async throws {
        for packet in client.takePackets() { transport.deliver(packet, from: client.address) }
        clock += milliseconds
        try await server.advance(by: milliseconds, at: clock)
        for datagram in transport.takeSent() where datagram.sender == client.address {
            try client.hear(datagram.packet)
        }
    }

    /// Lets both sides say all that they have to, and answer each other.
    ///
    /// A server sends to someone who hasn't entered yet only once a second when there is no news.
    ///
    /// - Parameter client: The client.
    /// - Throws: An error if the level ends.
    func settle(_ client: inout TestClient) async throws {
        for _ in 0..<12 {
            client.stayInTouch()
            try await step(&client)
        }
    }

    /// Asks for a challenge and then to join.
    ///
    /// - Parameters:
    ///   - client: The client.
    ///   - settings: The settings behind the name.
    /// - Throws: An error if the level ends.
    func join(_ client: inout TestClient, settings: String = "") async throws {
        client.say("getchallenge\n")
        try await step(&client)
        client.askToJoin(settings: settings)
        try await step(&client)
    }

    /// Lets a client join and enter the map.
    ///
    /// - Parameters:
    ///   - client: The client.
    ///   - settings: The settings behind the name.
    /// - Throws: An error if the level ends.
    func enter(_ client: inout TestClient, settings: String = "") async throws {
        try await join(&client, settings: settings)
        client.type("begin \(server.spawnCount)")
        try await settle(&client)
    }
}
