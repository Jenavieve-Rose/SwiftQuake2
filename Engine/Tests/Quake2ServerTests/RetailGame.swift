// SPDX-License-Identifier: GPL-2.0-or-later
// start_map and what goes with it in the reference's refgame.c.
import Foundation
import Quake2Collision
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport

@testable import Quake2Game
@testable import Quake2Server

/// A new game on one of id's maps, whose every frame can be compared with the reference's.
///
/// ```swift
/// let game = try await RetailGame("base1", mode: 1)
/// var reader = GameStateReader()
/// try await game.addFrame(to: &reader)
/// ```
@ServerActor
final class RetailGame {
    /// Whether every value goes to a file, to find the first that differs from the reference's.
    nonisolated static let isListing = ProcessInfo.processInfo.environment["SWIFTQUAKE2_EACH"] != nil

    /// The server.
    let server: GameServer<OwnTextGame>

    /// Where the server records.
    private let folder: TemporaryFolder

    /// What it has recorded, read up to the last frame.
    private var recording: FileHandle?

    /// The host's clock.
    private var clock: Int32 = 0

    /// Starts a new game.
    ///
    /// - Parameters:
    ///   - map: The map's name.
    ///   - mode: The skill of a game for one, 3 for a co-operative game or 4 for a deathmatch.
    ///   - rules: The value of `dmflags`, or `nil` for the server's own.
    ///   - text: The text that stands for the map's own, or `nil`.
    ///   - hasMonsters: Whether the map has its monsters.
    /// - Throws: An error if the map doesn't start.
    init(
        _ map: String, mode: Int, rules: Int? = nil, text: String? = nil, hasMonsters: Bool = false
    ) async throws {
        folder = try TemporaryFolder()
        try folder.write("", to: "readme.txt")
        let stage = try RetailData.installed.get().staged()
        let files = try GameFileSystem(GameFolders(data: stage.url, writeRoot: folder.url))
        server = GameServer(files: files, transport: ScriptedTransport()) {
            OwnTextGame(text: text, hasMonsters: hasMonsters)
        }
        var settings = [
            "deathmatch": mode == 4 ? "1" : "0", "coop": mode == 3 ? "1" : "0", "skill": mode < 3 ? "\(mode)" : "1",
            "maxclients": mode < 3 ? "1" : "4", "sv_audiblesounds": "0",
        ]
        if let rules { settings["dmflags"] = "\(rules)" }
        for (name, value) in settings { server.variables.set(name, to: value) }
        try await server.run(.map, CommandLine("map \(map)"))
    }

    /// The game's state.
    var world: GameWorld { server.game?.base.world ?? GameWorld() }

    /// Changes the game's state from outside.
    ///
    /// - Parameter change: The change.
    /// - Throws: What the change throws.
    func change(_ change: (inout GameWorld, inout ServerEngine) throws -> Void) throws {
        guard var game = server.game.take() else { return }
        defer { server.game = game }
        try change(&game.base.world, &server.engine)
    }

    /// Begins to record what the server sends.
    ///
    /// - Throws: An error if the file can't be written.
    func startRecording() async throws {
        try await server.run(.serverRecord, CommandLine("serverrecord frames"))
        recording = try FileHandle(forReadingFrom: folder.location("baseq2/demos/frames.dm2"))
        try recording?.seekToEnd()
    }

    /// Runs a frame.
    ///
    /// - Returns: What the server recorded.
    /// - Throws: An error if the level ends.
    func runFrame() async throws -> [UInt8] {
        clock += 100
        try await server.advance(by: 100, at: clock)
        return Array(try recording?.readToEnd() ?? Data())
    }

    /// Runs a frame, and adds all that is known then: the state, and what the server and the first player got.
    ///
    /// - Parameter reader: The reader.
    /// - Throws: An error if the level ends.
    func addFrame(to reader: inout GameStateReader) async throws {
        let sent = try await runFrame()
        reader.read(world, in: server.engine)
        reader.readSent(sent)
        reader.readSent(server.engine.clients[0].channel.reliable.bytes)
        server.engine.clients[0].channel.reliable.removeAll()
    }

    /// Writes every value to `swiftquake2-game-<name>.txt` in the temporary folder, if anyone asked for them.
    ///
    /// - Parameters:
    ///   - listing: The values.
    ///   - name: The end of the file's name.
    nonisolated static func save(_ listing: String?, as name: String) {
        guard isListing, let listing else { return }
        let file = URL.temporaryDirectory.appending(path: "swiftquake2-game-\(name).txt")
        try? Data(listing.utf8).write(to: file)
    }
}

/// The base game, which can be given another text than the map's.
///
/// ```swift
/// let game = OwnTextGame(text: "{\n\"classname\" \"worldspawn\"\n}\n")
/// ```
struct OwnTextGame: GameModule {
    /// The game.
    var base = BaseGame()

    /// The text that stands for the map's own, or `nil`.
    let text: String?

    /// Creates the game.
    ///
    /// - Parameters:
    ///   - text: The text that stands for each map's own, or `nil`.
    ///   - hasMonsters: Whether maps have their monsters.
    init(text: String?, hasMonsters: Bool = true) {
        self.text = text
        base.world.hasMonsters = hasMonsters
    }

    mutating func start(in engine: inout some GameEngine) throws(EngineError) { try base.start(in: &engine) }

    mutating func shutDown(in engine: inout some GameEngine) { base.shutDown(in: &engine) }

    mutating func spawnEntities(
        ofMap map: String, text: String, spawnPoint: String, in engine: inout some GameEngine
    ) throws(EngineError) {
        try base.spawnEntities(ofMap: map, text: self.text ?? text, spawnPoint: spawnPoint, in: &engine)
    }

    mutating func connect(
        _ player: EntityNumber, userInfo: inout InfoString, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        try base.connect(player, userInfo: &userInfo, in: &engine)
    }

    mutating func begin(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try base.begin(player, in: &engine)
    }

    mutating func update(
        _ userInfo: inout InfoString, of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        try base.update(&userInfo, of: player, in: &engine)
    }

    mutating func disconnect(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try base.disconnect(player, in: &engine)
    }

    mutating func runCommand(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try base.runCommand(of: player, in: &engine)
    }

    mutating func move(
        _ player: EntityNumber, by command: UserCommand, in engine: inout some GameEngine
    ) throws(EngineError) {
        try base.move(player, by: command, in: &engine)
    }

    mutating func runFrame(in engine: inout some GameEngine) throws(EngineError) { try base.runFrame(in: &engine) }

    mutating func runServerCommand(in engine: inout some GameEngine) throws(EngineError) {
        try base.runServerCommand(in: &engine)
    }

    mutating func savedSession(isAutosave: Bool, in engine: inout some GameEngine) -> SavedSession {
        base.savedSession(isAutosave: isAutosave, in: &engine)
    }

    func savedLevel(in engine: inout some GameEngine) -> SavedLevel { base.savedLevel(in: &engine) }

    func accepts(_ session: SavedSession, playerCount: Int) -> Bool {
        base.accepts(session, playerCount: playerCount)
    }

    func accepts(_ level: SavedLevel, with session: SavedSession?) -> Bool { base.accepts(level, with: session) }

    mutating func restore(_ session: SavedSession, in engine: inout some GameEngine) {
        base.restore(session, in: &engine)
    }

    mutating func restore(_ level: SavedLevel, isReturn: Bool, in engine: inout some GameEngine) {
        base.restore(level, isReturn: isReturn, in: &engine)
    }
}
