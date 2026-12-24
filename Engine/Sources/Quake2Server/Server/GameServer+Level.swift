// SPDX-License-Identifier: GPL-2.0-or-later
// SV_InitGame, SV_SpawnServer and SV_CreateBaseline of id's server/sv_init.c, and SV_Shutdown of sv_main.c.
import Foundation
import Quake2Assets
import Quake2Collision
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// The rules of the variables that a new game sets itself.
private let gameRules: ConsoleVariable.Flags = [.serverInfo, .latch]

extension GameServer {
    // MARK: A new game

    /// Starts a new game, after ending the one that runs (`SV_InitGame`).
    ///
    /// - Throws: `EngineError` if the game can't start.
    func startNewGame() throws(EngineError) {
        if isRunning {
            shutDown(message: "Server restarted\n", reconnects: true)
        } else {
            ask(.dropClient)
            ask(.showLoading)
        }
        engine.variables.applyLatchedValues()
        isRunning = true
        let playerLimit = settlePlayerLimit()
        spawnCount = random.next()
        engine.makePlaces(playerLimit)
        ask(.openNetwork(playerLimit > 1))
        try startGame()
    }

    /// Returns how many players there can be.
    ///
    /// - Parameters:
    ///   - number: How many the operator wants.
    ///   - isDeathmatch: `true` in a deathmatch.
    ///   - isCooperative: `true` in a cooperative game.
    /// - Returns: The number, which is 1 in a game for one.
    static func playerLimit(wanted number: Int32, isDeathmatch: Bool, isCooperative: Bool) -> Int {
        let wanted = Int(number)
        if isDeathmatch { return wanted <= 1 ? 8 : min(wanted, MessageLimits.playerCount) }
        guard isCooperative else { return 1 }
        return 2...4 ~= wanted ? wanted : 4
    }

    /// Brings the kind of game and the number of players into agreement.
    ///
    /// - Returns: How many can play. A fraction doesn't count (bug B-6.18).
    private func settlePlayerLimit() -> Int {
        if engine.variables[ServerVariables.cooperative], engine.variables[ServerVariables.deathmatch] {
            engine.log("Deathmatch and Coop both set, disabling Coop\n")
            engine.variables.replace("coop", with: "0", flags: gameRules)
        }
        if engine.variables[ServerVariables.isDedicated], !engine.variables[ServerVariables.cooperative] {
            engine.variables.replace("deathmatch", with: "1", flags: gameRules)
        }
        let limit = Self.playerLimit(
            wanted: engine.variables[ServerVariables.playerLimit],
            isDeathmatch: engine.variables[ServerVariables.deathmatch],
            isCooperative: engine.variables[ServerVariables.cooperative])
        if limit == 1 || engine.variables["maxclients"]?.value != Float(limit) {
            engine.variables.replace("maxclients", with: "\(limit)", flags: gameRules)
        }
        return limit
    }

    /// Ends the game, and tells the players (`SV_Shutdown`).
    ///
    /// - Parameters:
    ///   - message: What the players' consoles show.
    ///   - reconnects: `true` if the players are to connect again.
    public func shutDown(message: String, reconnects: Bool) {
        sendFarewell(message, reconnects: reconnects)
        stopGame()
        engine.reset()
        demo = nil
        recording = nil
        isRunning = false
        isAttractLoop = false
        time = 0
        spawnCount = 0
        challenges = ChallengeList()
        levelName = ""
        frameNumber = 0
        levelTime = 0
        baselines = EntityBaselines()
    }

    /// Sends every player a last message, twice because it may get lost (`SV_FinalMessage`).
    ///
    /// - Parameters:
    ///   - message: What the players' consoles show.
    ///   - reconnects: `true` if the players are to connect again.
    private func sendFarewell(_ message: String, reconnects: Bool) {
        var writer = MessageWriter()
        writer.write(.print(.high, message))
        writer.write(reconnects ? .reconnect : .disconnect)
        for _ in 0..<2 {
            for place in engine.clients.indices where engine.clients[place].phase.isJoined {
                transmit(writer.bytes, toPlace: place)
            }
        }
    }

    // MARK: A new level

    /// Loads a level and takes the players along (`SV_SpawnServer`).
    ///
    /// - Parameters:
    ///   - name: The map's name, or that of a film, a picture or a demo.
    ///   - spawnPoint: The place where the players arrive, or an empty string.
    ///   - phase: What kind of level it is.
    ///   - isLoad: `true` if a saved game is loaded.
    /// - Throws: `EngineError` if there is no such map, or the game can't play it.
    func startLevel(
        _ name: String, spawnPoint: String, as phase: ServerPhase, isLoad: Bool
    ) throws(EngineError) {
        if isAttractLoop { engine.variables.set("paused", to: "0") }
        engine.log("------- Server Initialization -------\n")
        engine.logForDevelopers("SpawnServer: \(name)\n")
        demo = nil
        // A player who is halfway through joining notices the new number and starts again.
        spawnCount &+= 1
        engine.phase = .dead
        time = 0
        frameNumber = 0
        levelTime = 1000
        levelName = name
        baselines = EntityBaselines()
        engine.restartPlayers()

        let file = phase == .playing ? try mapFile(named: "maps/\(name).bsp") : nil
        engine.startLevel(on: file.map { CollisionMap($0) } ?? .empty)
        fillConfigStrings(name: name, isMap: file != nil)
        try registerBrushModels()

        engine.phase = .loading
        try callGame { [levelName] (game, engine) throws(EngineError) in
            try game.spawnEntities(
                ofMap: levelName, text: file?.entityText ?? "", spawnPoint: spawnPoint, in: &engine)
        }
        // Two frames let everything settle.
        for _ in 0..<2 { try callGame { (game, engine) throws(EngineError) in try game.runFrame(in: &engine) } }
        engine.phase = phase
        makeBaselines()
        try takeUpLevel(isLoad: isLoad)
        engine.variables.replace("mapname", with: name, flags: [.serverInfo, .writeProtected])
        engine.log("-------------------------------------\n")
    }

    /// Loads a map.
    ///
    /// - Parameter name: The map's file.
    /// - Returns: The map.
    /// - Throws: `EngineError.drop` if it is missing or damaged.
    private func mapFile(named name: String) throws(EngineError) -> BSPFile {
        guard let file = files.file(named: name) else { throw .drop("Couldn't load \(name)") }
        let contents = try file.contents()
        do throws(MalformedDataError) {
            return try BSPFile(contents, name: name)
        } catch {
            throw .drop("\(error)")
        }
    }

    /// Sets the texts that the server itself knows.
    ///
    /// - Parameters:
    ///   - name: The level's name, which stands for its title until the game sets one.
    ///   - isMap: Whether there is a map to load.
    private func fillConfigStrings(name: String, isMap: Bool) {
        engine.configStrings.set(.mapName, to: name)
        let steering = engine.variables[ServerVariables.airAcceleration]
        let isDeathmatch = engine.variables[ServerVariables.deathmatch]
        engine.configStrings.set(.airAcceleration, to: isDeathmatch ? Self.shortText(steering) : "0")
        if isMap { engine.configStrings.set(.model(ModelIndex(rawValue: 1)), to: "maps/\(name).bsp") }
        engine.configStrings.set(.mapChecksum, to: "\(Int32(bitPattern: engine.world.map.checksum))")
    }

    /// Returns a number with up to six digits, as C's `%g` writes it.
    ///
    /// - Parameter value: The number.
    /// - Returns: The text.
    private static func shortText(_ value: Float) -> String {
        // The format is a constant with one number, so nothing can be read that isn't there.
        unsafe String(format: "%g", Double(value))
    }

    /// Enters the map's own models into the list of models.
    ///
    /// - Throws: `EngineError.drop` if the map has more than fit.
    private func registerBrushModels() throws(EngineError) {
        for model in engine.world.map.models.indices.dropFirst() {
            guard let number = UInt8(exactly: model + 1) else { throw .drop("*Index: overflow") }
            let index = ModelIndex(rawValue: number)
            engine.configStrings.set(.model(index), to: "*\(model)")
            engine.world.setBrushModel(index, to: model)
        }
    }

    /// Notes what each entity is like at the start, so that its first appearance costs little (`SV_CreateBaseline`).
    private func makeBaselines() {
        for index in 1..<max(engine.entityCount, 1) {
            guard let number = EntityNumber(index), engine[number].isInUse, engine[number].state.isWorthBaseline else {
                continue
            }
            engine[number].state.number = number
            engine[number].state.oldOrigin = engine[number].state.origin
            baselines[number] = engine[number].state
        }
    }
}

extension EntityState {
    /// Whether the entity can be seen or heard, so that clients get a baseline of it.
    var isWorthBaseline: Bool {
        model != .none || sound != .none || !effects.isEmpty
    }
}
