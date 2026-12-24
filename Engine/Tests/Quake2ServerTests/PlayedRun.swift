// SPDX-License-Identifier: GPL-2.0-or-later
// The runs of the reference's program refplay that play id's own game, and the operator of its play_script.c.
import Foundation
import Quake2Collision
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport

@testable import Quake2Server

/// A run of the server with the base game without monsters, and with clients who play it.
///
/// ```swift
/// let rows = try await PlayedRun.frags.rows(on: server, transport: transport)
/// ```
@ServerActor
struct PlayedRun {
    /// The step after which every value is listed and the run ends, or `nil`.
    nonisolated private static let listedStep =
        ProcessInfo.processInfo.environment["SWIFTQUAKE2_STEP"].flatMap { Int($0) }

    /// The run's name in the reference's program.
    let name: String

    /// The map's name.
    let map: String

    /// How many can play, and how many clients there are.
    let players: Int

    /// The console variable that says what kind of game it is, or `nil` for one player alone.
    let mode: String?

    /// How many steps there are.
    let steps: Int

    /// The seed.
    let seed: UInt64

    /// What the clients do.
    let kind: PlayerScript.Kind

    /// How many steps the only player has been dead.
    private var deadSteps = 0

    /// One player alone on the first map (T8.1).
    static let base1 = PlayedRun(
        name: "base1", map: "base1", players: 1, mode: nil, steps: 4000, seed: 0x8100, kind: .alone)

    /// A deathmatch for four (T8.4).
    static let frags = PlayedRun(
        name: "frags", map: "q2dm1", players: 4, mode: "deathmatch", steps: 4000, seed: 0x8400, kind: .frags)

    /// Every weapon, fired at a player and at the wall (T8.2).
    static let armoury = PlayedRun(
        name: "armoury", map: "base1", players: 2, mode: "deathmatch", steps: 3520, seed: 0x8200, kind: .armoury)

    /// Three players together, who go from map to map (T8.5).
    static let partners = PlayedRun(
        name: "partners", map: "base1", players: 3, mode: "coop", steps: 4000, seed: 0x8500, kind: .together)

    /// Eight players who talk more than they play, with passwords and refused addresses (T8.6).
    static let chat = PlayedRun(
        name: "chat", map: "q2dm1", players: 8, mode: "deathmatch", steps: 2000, seed: 0x8600, kind: .chat)

    /// Three players in water, slime and lava, who run out of ammunition (T8.1).
    static let wet = PlayedRun(
        name: "wet", map: "fact2", players: 3, mode: "deathmatch", steps: 3000, seed: 0x8700, kind: .wet)

    /// Three players together on a map whose places for them id's code has to make, and who come dead into the next.
    static let guests = PlayedRun(
        name: "guests", map: "security$jail3", players: 3, mode: "coop", steps: 1200, seed: 0x8800, kind: .guests)

    /// Creates a run.
    ///
    /// - Parameters:
    ///   - name: Its name in the reference's program.
    ///   - map: The map's name.
    ///   - players: How many can play.
    ///   - mode: The variable of the kind of game, or `nil`.
    ///   - steps: How many steps there are.
    ///   - seed: The seed.
    ///   - kind: What the clients do.
    init(
        name: String, map: String, players: Int, mode: String?, steps: Int, seed: UInt64, kind: PlayerScript.Kind
    ) {
        self.name = name
        self.map = map
        self.players = players
        self.mode = mode
        self.steps = steps
        self.seed = seed
        self.kind = kind
    }

    /// Runs the steps, and compares each hundred with the reference's.
    ///
    /// With `SWIFTQUAKE2_EACH=1` the file `swiftquake2-played-<name>.tsv` in the temporary folder gets a row for every
    /// packet and one for the state after every step, and all values after the step `SWIFTQUAKE2_STEP`.
    ///
    /// - Parameters:
    ///   - server: The server, which is new.
    ///   - transport: Its transport.
    ///   - check: Takes each row as it is ready, and throws to stop the run.
    /// - Throws: An error if the level ends, or what `check` throws.
    mutating func play(
        on server: GameServer<BaseGame>, transport: ScriptedTransport, check: (Int, [String]) throws -> Void
    ) async throws {
        try await prepare(server)
        var line = ScriptedLine(
            transport: transport, conditions: ScriptedConditions(), generator: SeededGenerator(seed: seed))
        var clients = (0..<players).map { ScriptedClient(number: $0, isLocal: mode == nil) }
        var row = ScriptedRun.Row()
        defer { PacketListing.shared?.flush(to: "played-\(name)", players: players) }
        for step in 1...steps {
            try await operate(server, at: step, using: &line.generator)
            line.script = PlayerScript(kind: kind, step: step, aims: aims(on: server))
            for index in clients.indices { clients[index].step(&line) }
            try await server.advance(by: 50, at: Int32(step * 50))
            row.deliver(transport.takeSent(), of: map, frame: server.frameNumber, to: &clients, line: &line)
            row.add(server.engine)
            addState(of: server, at: step, to: &row)
            if step == Self.listedStep { return }
            guard step % 100 == 0 else { continue }
            let joined = server.engine.clients.count { $0.phase == .spawned }
            try check(step / 100 - 1, [map, "\(players)", "\(step)", "\(joined)"] + row.columns)
            row = ScriptedRun.Row()
        }
    }

    /// Adds all that the game knows (`add_state`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    ///   - row: The row that gets it.
    private func addState(of server: GameServer<BaseGame>, at step: Int, to row: inout ScriptedRun.Row) {
        guard let world = server.game?.world else { return }
        var reader = GameStateReader(label: "\(step)", isListing: step == Self.listedStep)
        reader.tellsPlayers = true
        reader.digest = row.digest
        reader.read(world, in: server.engine)
        row.digest = reader.digest
        guard let listing = PacketListing.shared else { return }
        listing.add(lines: reader.listing ?? "")
        listing.add(lines: "state/\(step)\t\(world.random.callCount)\t\(row.digest.text)\n")
    }

    /// Starts the map.
    ///
    /// - Parameter server: The server.
    /// - Throws: An error if the map can't be played.
    private func prepare(_ server: GameServer<BaseGame>) async throws {
        let settings = [
            "sv_enforcetime": "0", "timeout": "3", "sv_reconnect_limit": "1", "sv_audiblesounds": "0",
            "deathmatch": mode == "deathmatch" ? "1" : "0", "coop": mode == "coop" ? "1" : "0",
            "maxclients": "\(players)", "cheats": "1",
        ]
        for (name, value) in settings { server.variables.set(name, to: value) }
        // Only gamemap takes a start behind the map's name.
        let command = map.contains("$") ? OperatorCommand.gameMap : .map
        try await server.run(command, CommandLine("\(command.rawValue) \"\(map)\""))
    }

    // MARK: The operator

    /// Does what the operator does at a step (`operate_game`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    ///   - generator: The source of the numbers.
    /// - Throws: An error if the level ends.
    private mutating func operate(
        _ server: GameServer<BaseGame>, at step: Int, using generator: inout SeededGenerator
    ) async throws {
        // A dead player leaves the quad damage behind.
        if step == 1, kind == .armoury { server.variables.set("dmflags", to: "16384") }
        if kind == .armoury {
            if step % PlayerScript.round == 8 { faceEachOther(on: server) }
            return
        }
        if kind == .frags { changeRules(on: server, at: step) }
        if kind == .chat { try await guardDoor(of: server, at: step) }
        if kind == .wet, generator.number(below: 40) == 0 { drownSomeone(on: server, using: &generator) }
        if kind == .guests, step == 600 { try await server.run(.gameMap, CommandLine("gamemap \"jail3$security\"")) }
        if kind != .chat, generator.number(below: kind == .together ? 8 : 30) == 0 {
            Self.moveSomeone(of: players, on: server, using: &generator)
        }
        guard kind == .alone else { return }
        // A player alone who dies loads a saved game, which comes in Phase 9, so the operator begins the map again.
        if let player = spawnedPlayers(on: server).first?.player,
            [.dead, .gib, .frozen].contains(server.engine[player: player]?.state.movement.kind)
        {
            deadSteps += 1
        }
        guard deadSteps == 60 else { return }
        deadSteps = 0
        try await server.run(.map, CommandLine("map \(map)"))
    }

    /// Changes the rules of a deathmatch now and then (`change_rules`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    private func changeRules(on server: GameServer<BaseGame>, at step: Int) {
        let flags = ["0", "16388", "1544", "320", "144", "40962", "2049", "1024"]
        if step % 400 == 0 { server.variables.set("dmflags", to: flags[step / 400 % flags.count]) }
        switch step {
        case 3000: server.variables.set("timelimit", to: "0.01")
        case 3300: server.variables.set("timelimit", to: "0")
        case 3500: server.variables.set("fraglimit", to: "1")
        default: break
        }
    }

    /// Refuses addresses and asks for a password now and then (`guard_the_door`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    /// - Throws: An error if the level ends.
    private func guardDoor(of server: GameServer<BaseGame>, at step: Int) async throws {
        switch step {
        case 200: try await server.run(.game, CommandLine("sv addip 10.0.0.3"))
        case 500: try await server.run(.game, CommandLine("sv removeip 10.0.0.3"))
        case 600: try await server.run(.game, CommandLine("sv addip 10.0.0.2"))
        case 700: server.variables.set("filterban", to: "0")
        case 1000: server.variables.set("filterban", to: "1")
        case 1200: server.variables.set("password", to: "sesame")
        case 1300: server.variables.set("spectator_password", to: "sesame")
        case 1400: server.variables.set("dmflags", to: "64")
        case 1500: server.variables.set("maxspectators", to: "1")
        case 1600:
            server.variables.set("password", to: "none")
            server.variables.set("spectator_password", to: "")
        case 1700: server.variables.set("timelimit", to: "0.01")
        case 1900: server.variables.set("timelimit", to: "0")
        default: break
        }
    }
}
