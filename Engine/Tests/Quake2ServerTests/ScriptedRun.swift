// SPDX-License-Identifier: GPL-2.0-or-later
// The runs of the reference's program refplay.
import Foundation
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport

@testable import Quake2Server

/// A run of the server with the scripted game and scripted clients.
///
/// ```swift
/// let rows = try await ScriptedRun.crowd.rows(on: server, transport: transport)
/// ```
struct ScriptedRun: Sendable {
    /// Where the scripted game puts its crowd, and what the map has there.
    typealias Spot = SIMD3<Int>

    /// The map's name.
    let map: String

    /// How many can play, and how many scripted clients there are.
    let players: Int

    /// The console variable that says what kind of game it is, or `nil` for one player alone.
    var mode: String?

    /// How many steps there are.
    let steps: Int

    /// The line and the players.
    var conditions = ScriptedConditions()

    /// The seed.
    let seed: UInt64

    /// Where the crowd is.
    let spot: Spot

    /// The number of movers, of doors between areas and of areas.
    let counts: Spot

    /// Another map to go to in the middle, and where its crowd is.
    var next: (map: String, spot: Spot)?

    /// One player alone, on the Mac that the server runs on.
    static let alone = ScriptedRun(
        map: "base1", players: 1, steps: 1000, seed: 0x6200, spot: [-392, 840, -104], counts: [8, 3, 3])

    /// As many players as a map of Quake II was made for, on a perfect line.
    static let crowd = ScriptedRun(
        map: "q2dm1", players: 32, mode: "deathmatch", steps: 600, seed: 0x6400, spot: [544, 352, 482],
        counts: [2, 1, 2])

    /// Players on a line that loses, delays and repeats packets.
    static let lossy = ScriptedRun(
        map: "fact1", players: 8, mode: "deathmatch", steps: 1000, conditions: ScriptedConditions(loss: 25),
        seed: 0x6500, spot: [-496, 192, 24], counts: [8, 9, 4])

    /// Players who fall silent, leave and join again while the map changes.
    static let wild = ScriptedRun(
        map: "base1", players: 12, mode: "deathmatch", steps: 1600,
        conditions: ScriptedConditions(loss: 5, isWild: true), seed: 0x6600, spot: [-392, 840, -104],
        counts: [8, 3, 3], next: ("strike", [2400, 32, -592]))

    /// Players who play the maps for one player together, and go to a new unit.
    static let together = ScriptedRun(
        map: "jail1", players: 4, mode: "coop", steps: 1000, conditions: ScriptedConditions(loss: 2, isWild: true),
        seed: 0x6610, spot: [-2984, -792, -88], counts: [8, 1, 2], next: ("*base2$bunk1", [-32, -32, 8]))

    /// Runs the steps.
    ///
    /// - Parameters:
    ///   - server: The server, which is new.
    ///   - transport: Its transport.
    /// - Returns: The rows that the capture has for the run. With `SWIFTQUAKE2_EACH=1` the file
    ///   `swiftquake2-packets-<map>-<players>.tsv` in the temporary folder gets a row for every packet, as the reference writes them.
    /// - Throws: An error if the level ends.
    @ServerActor
    func rows(on server: GameServer<ScriptedGame>, transport: ScriptedTransport) async throws -> [[String]] {
        var clock: Int32 = 0
        try await prepare(server)
        _ = transport.takeSent()
        var line = ScriptedLine(transport: transport, conditions: conditions, generator: SeededGenerator(seed: seed))
        var clients = (0..<players).map { ScriptedClient(number: $0, isLocal: mode == nil) }
        var rows: [[String]] = []
        var row = Row()
        defer { PacketListing.shared?.flush(to: map, players: players) }
        for step in 1...steps {
            try await operate(server, at: step)
            for index in clients.indices { clients[index].step(&line) }
            clock += 50
            try await server.advance(by: 50, at: clock)
            row.deliver(transport.takeSent(), of: map, frame: server.frameNumber, to: &clients, line: &line)
            row.add(server.engine)
            PacketListing.shared?.add(step: step, of: map, generator: line.generator)
            guard step % 100 == 0 else { continue }
            let joined = server.engine.clients.count { $0.phase == .spawned }
            rows.append([map, "\(players)", "\(step)", "\(joined)"] + row.columns)
            row = Row()
        }
        return rows
    }

    /// Ends what ran before, and starts the map.
    ///
    /// - Parameter server: The server.
    /// - Throws: An error if the map can't be played.
    @ServerActor
    private func prepare(_ server: GameServer<ScriptedGame>) async throws {
        try await server.run(.killServer, CommandLine("killserver"))
        let settings = [
            "sv_enforcetime": "0", "timeout": "3", "sv_reconnect_limit": "1", "sv_audiblesounds": "0",
            "deathmatch": mode == "deathmatch" ? "1" : "0", "coop": mode == "coop" ? "1" : "0",
            "maxclients": "\(players)", "movers": "\(counts.x)", "portals": "\(counts.y)", "areas": "\(counts.z)",
        ]
        for (name, value) in settings { server.variables.set(name, to: value) }
        place(spot, on: server)
        try await server.run(.map, CommandLine("map \(map)"))
    }

    /// Says where the crowd is.
    ///
    /// - Parameters:
    ///   - spot: The place.
    ///   - server: The server.
    @ServerActor
    private func place(_ spot: Spot, on server: GameServer<ScriptedGame>) {
        server.variables.set("spot_x", to: "\(spot.x)")
        server.variables.set("spot_y", to: "\(spot.y)")
        server.variables.set("spot_z", to: "\(spot.z)")
    }

    /// Types what the operator types at a step.
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    /// - Throws: An error if the level ends.
    @ServerActor
    private func operate(_ server: GameServer<ScriptedGame>, at step: Int) async throws {
        if step == 300 { server.variables.set("sv_enforcetime", to: conditions.isWild ? "0" : "1") }
        if step == 350 { try await server.run(.game, CommandLine("sv good evening")) }
        guard conditions.isWild, let next else { return }
        if step == 400 { try await server.run(.kick, CommandLine("kick 1")) }
        if step == 500 {
            place(next.spot, on: server)
            try await server.run(.gameMap, CommandLine("gamemap \(next.map)"))
        }
        if step == 900 {
            place(spot, on: server)
            try await server.run(.map, CommandLine("map \(map)"))
        }
    }

    /// What a hundred steps gave.
    private struct Row {
        /// How many packets the server sent.
        private var packetCount = 0

        /// How many bytes they had.
        private var byteCount = 0

        /// All of them.
        private var digest = CaptureDigest()

        /// The last columns of the row.
        var columns: [String] { ["\(packetCount)", "\(byteCount)", digest.text] }

        /// Adds every entity.
        ///
        /// - Parameter engine: The engine with the entities.
        mutating func add(_ engine: ServerEngine) {
            digest.add(engine.entityCount)
            for index in 0..<engine.entityCount {
                guard let number = EntityNumber(index) else { continue }
                let entity = engine[number]
                digest.add(entity.isInUse)
                guard entity.isInUse else { continue }
                add(entity.state)
                digest.add(entity.flags.rawValue)
                digest.add(entity.solidity.rawValue)
                let owner = engine.entity(entity.owner).flatMap { engine[$0].isInUse ? $0.index : nil }
                digest.add(owner ?? 0)
                digest.add(entity.linkCount)
                digest.add(entity.clusterCount ?? -1)
                digest.add(entity.area)
                digest.add(entity.secondArea)
                digest.add(entity.absoluteBox.minimum)
                digest.add(entity.absoluteBox.maximum)
            }
        }

        /// Adds what the clients can know of an entity.
        ///
        /// - Parameter state: The entity's state.
        private mutating func add(_ state: EntityState) {
            digest.add(state.origin)
            digest.add(state.angles)
            digest.add(state.oldOrigin)
            digest.add(Int(state.model.rawValue))
            digest.add(Int(state.model2.rawValue))
            digest.add(Int(state.frame))
            digest.add(Int(state.skin))
            digest.add(Int(state.effects.rawValue))
            digest.add(Int(state.renderFlags.rawValue))
            digest.add(Int(state.solid))
            digest.add(Int(state.sound.rawValue))
            digest.add(Int(state.event.rawValue))
        }

        /// Adds what the server sent, and passes on what the line doesn't lose.
        ///
        /// - Parameters:
        ///   - packets: The packets with where they go.
        ///   - map: The name of the run's map.
        ///   - frame: The server's frame when it sent them.
        ///   - clients: The clients.
        ///   - line: The line.
        mutating func deliver(
            _ packets: [Datagram], of map: String, frame: Int32, to clients: inout [ScriptedClient],
            line: inout ScriptedLine
        ) {
            for datagram in packets {
                guard let client = clients.firstIndex(where: { $0.address == datagram.sender }) else { continue }
                packetCount += 1
                byteCount += datagram.packet.count
                digest.add(client)
                digest.add(datagram.packet.count)
                digest.add(datagram.packet)
                PacketListing.shared?.add(datagram.packet, label: "\(map)/\(client)/\(frame)")
                if line.generator.number(below: 100) >= line.conditions.loss {
                    clients[client].inbox.append(ScriptedClient.Arrival(packet: datagram.packet, frame: frame))
                }
            }
        }
    }
}
