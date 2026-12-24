// SPDX-License-Identifier: GPL-2.0-or-later
// The runs of the reference's program refplay that have monsters.
import Foundation
import Quake2Collision
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// A run of id's game with its monsters and one scripted player.
///
/// ```swift
/// var run = HuntedRun(name: "fact1", map: "fact1", skill: 1, steps: 6000, seed: 0x9210, kind: .hunt)
/// try await run.play(against: rows)
/// ```
@ServerActor
struct HuntedRun {
    /// The step whose every value is listed, or `nil` for none (`SWIFTQUAKE2_STEP`).
    nonisolated private static let listedStep =
        ProcessInfo.processInfo.environment["SWIFTQUAKE2_STEP"].flatMap { Int($0) }

    /// What the rows are called.
    let name: String

    /// The map.
    let map: String

    /// The entities that stand for the map's own, or `nil`.
    var text: String?

    /// How hard the game is, from 0 to 3.
    let skill: Int

    /// How many steps of 50 ms the run has.
    let steps: Int

    /// Where the numbers begin.
    let seed: UInt64

    /// What the player and the operator do.
    let kind: HunterScript.Kind

    /// For how many steps the player has been dead.
    var deadSteps = 0

    /// The steps before which the game goes into a file and comes back from it.
    var saves: Set<Int> = []

    /// Creates a run.
    ///
    /// - Parameters:
    ///   - name: What the rows are called.
    ///   - map: The map.
    ///   - text: The entities that stand for the map's own, or `nil`.
    ///   - skill: How hard the game is, from 0 to 3.
    ///   - steps: How many steps of 50 ms the run has.
    ///   - seed: Where the numbers begin.
    ///   - kind: What the player and the operator do.
    nonisolated init(
        name: String, map: String, text: String? = nil, skill: Int, steps: Int, seed: UInt64, kind: HunterScript.Kind
    ) {
        self.name = name
        self.map = map
        self.text = text
        self.skill = skill
        self.steps = steps
        self.seed = seed
        self.kind = kind
    }

    /// Returns the rounds of a file (`run_rounds`).
    ///
    /// - Parameters:
    ///   - file: The file's name among the fixtures.
    ///   - kind: What the player and the operator do.
    ///   - seed: The number before the first round's.
    /// - Returns: A run for each round.
    /// - Throws: An error if there is no such file, or a round without a name, a map, a skill or a length.
    nonisolated static func rounds(of file: String, kind: HunterScript.Kind, seed: UInt64) throws -> [HuntedRun] {
        let folder = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Fixtures")
        let text = try String(contentsOf: folder.appending(path: file), encoding: .utf8)
        var runs: [HuntedRun] = []
        for round in ("\n" + text).components(separatedBy: "\nround ").dropFirst() {
            let end = round.firstIndex(of: "\n") ?? round.endIndex
            let words = round[..<end].split(separator: " ")
            guard words.count == 4, let skill = Int(words[2]), let steps = Int(words[3]) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            runs.append(
                HuntedRun(
                    name: String(words[0]), map: String(words[1]), text: String(round[end...]), skill: skill,
                    steps: steps, seed: seed + UInt64(runs.count) + 1, kind: kind))
        }
        return runs
    }

    /// Plays the run and compares each hundred steps with the reference's row.
    ///
    /// - Parameter check: Called with the number of each row, from 0, and its columns.
    /// - Throws: An error if the server fails, or what `check` throws.
    mutating func play(check: (Int, [String]) throws -> Void) async throws {
        let folder = try TemporaryFolder()
        let stage = try RetailData.installed.get().staged()
        let files = try GameFileSystem(GameFolders(data: stage.url, writeRoot: folder.url))
        let transport = ScriptedTransport()
        let text = text
        let server = GameServer(files: files, transport: transport) { OwnTextGame(text: text) }
        try await prepare(server)
        var line = ScriptedLine(
            transport: transport, conditions: ScriptedConditions(), generator: SeededGenerator(seed: seed))
        var clients = [ScriptedClient(number: 0, isLocal: true)]
        var row = ScriptedRun.Row()
        defer { PacketListing.shared?.flush(to: "hunted-\(name)", players: 1) }
        for step in 1...steps {
            if saves.contains(step) { try replaceGame(of: server) }
            if kind == .tour { try await carryOutRequests(of: server) }
            try await operate(server, at: step, using: &line.generator)
            let prey = prey(of: clients[0].habit, on: server)
            line.script = PlayerScript(hunter: HunterScript(kind: kind, step: step, prey: prey))
            clients[0].step(&line)
            try await server.advance(by: 50, at: Int32(step * 50))
            row.deliver(transport.takeSent(), of: map, frame: server.frameNumber, to: &clients, line: &line)
            row.add(server.engine)
            addState(of: server, at: step, to: &row)
            PacketListing.shared?.add(step: step, of: map, generator: line.generator)
            if step == Self.listedStep { return }
            guard step % 100 == 0 else { continue }
            let joined = server.engine.clients.count { $0.phase == .spawned }
            try check(
                step / 100 - 1, [kind == .tour ? server.levelName : name, "1", "\(step)", "\(joined)"] + row.columns)
            row = ScriptedRun.Row()
        }
    }

    /// Puts a new game in place of the one that runs, with nothing but what two files of a saved game hold.
    ///
    /// The player stays joined, which the player of a loaded game does not. The session is taken as the server's own
    /// saves take it, because a save by hand also notes the player's health, which a game without a save doesn't.
    ///
    /// - Parameter server: The server.
    /// - Throws: An error if a file can't be written, read or used.
    private func replaceGame(of server: GameServer<OwnTextGame>) throws {
        guard var game = server.game.take() else { return }
        let session = game.savedSession(isAutosave: true, in: &server.engine)
        let level = SavedMap<OwnTextGame>(
            texts: server.engine.configStrings, doors: Data(server.engine.areas.savedState),
            level: game.savedLevel(in: &server.engine))
        let files = (
            session: try SaveFile.bytes(of: session, game: "baseq2"),
            level: try SaveFile.bytes(of: level, game: "baseq2")
        )
        let joined = game.base.world.players.map(\.belongings.isConnected)
        let read = try SaveFile.value(SavedMap<OwnTextGame>.self, in: files.level, game: "baseq2")
        let readSession = try SaveFile.value(SavedSession.self, in: files.session, game: "baseq2")
        game = OwnTextGame(text: text)
        try #require(game.accepts(readSession, playerCount: joined.count))
        try #require(game.accepts(read.level, with: readSession))
        game.restore(readSession, in: &server.engine)
        game.restore(read.level, isReturn: false, in: &server.engine)
        game.base.world.session.isAutosaved = false
        for (index, isJoined) in joined.enumerated() {
            game.base.world.players[index].belongings.isConnected = isJoined
        }
        server.engine.configStrings = read.texts
        try server.engine.areas.restore(from: Array(read.doors), name: server.levelName)
        server.game = game
    }

    /// Runs what the game wrote to the console, as the host does before each frame.
    ///
    /// - Parameter server: The server.
    /// - Throws: An error if the level can't be played.
    private func carryOutRequests(of server: GameServer<OwnTextGame>) async throws {
        for case .run(let text) in server.takeRequests() {
            for line in text.split(separator: "\n") {
                let line = CommandLine(String(line))
                guard let command = OperatorCommand(rawValue: line[0]) else { continue }
                try await server.run(command, line)
            }
        }
    }

    /// Adds all that the game knows to a row, and lists it for the chosen step.
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    ///   - row: The row.
    private func addState(of server: GameServer<OwnTextGame>, at step: Int, to row: inout ScriptedRun.Row) {
        guard let world = server.game?.base.world else { return }
        var reader = GameStateReader(label: "\(step)", isListing: step == Self.listedStep)
        reader.tellsPlayers = true
        reader.tellsMonsters = true
        reader.digest = row.digest
        reader.read(world, in: server.engine)
        row.digest = reader.digest
        guard let listing = PacketListing.shared else { return }
        listing.add(lines: reader.listing ?? "")
        listing.add(lines: "state/\(step)\t\(world.random.callCount)\t\(row.digest.text)\n")
    }

    /// Sets the server's variables and starts the map.
    ///
    /// - Parameter server: The server.
    /// - Throws: An error if the map can't start.
    private func prepare(_ server: GameServer<OwnTextGame>) async throws {
        let settings = [
            "sv_enforcetime": "0", "timeout": "3", "sv_reconnect_limit": "1", "sv_audiblesounds": "0",
            "deathmatch": "0", "coop": "0", "maxclients": "1", "cheats": "1", "skill": "\(skill)",
        ]
        for (name, value) in settings { server.variables.set(name, to: value) }
        try await server.run(.map, CommandLine("map \(map)"))
    }
}
