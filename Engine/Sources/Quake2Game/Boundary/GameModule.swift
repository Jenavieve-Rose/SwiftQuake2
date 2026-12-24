// SPDX-License-Identifier: GPL-2.0-or-later
// game_export_t of id's game/game.h.
public import Quake2Collision
public import Quake2Foundation
public import Quake2Networking

/// A type that holds the rules of a game, which the server runs.
///
/// The server starts a game once with ``start(in:)``, fills it with ``spawnEntities(ofMap:text:spawnPoint:in:)`` for
/// each map, and then calls ``runFrame(in:)`` ten times a second. In between it passes on what the players do. Every
/// call brings the ``GameEngine``, through which the game reaches the entities, the map and the players' screens.
///
/// A call that throws `EngineError.drop` ends the level with the message on the console, as `gi.error` does.
///
/// ```swift
/// var game = ScriptedGame()
/// try game.start(in: &engine)
/// try game.spawnEntities(ofMap: "base1", text: map.entityText, spawnPoint: "", in: &engine)
/// try game.runFrame(in: &engine)
/// ```
public protocol GameModule: Sendable {
    /// Prepares the game before its first map (`Init`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the game can't start.
    mutating func start(in engine: inout some GameEngine) throws(EngineError)

    /// Ends the game (`Shutdown`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    mutating func shutDown(in engine: inout some GameEngine)

    /// Fills a new map with its entities (`SpawnEntities`).
    ///
    /// The places still hold the entities of the last map, so that the game can save what the players take along. The
    /// game empties them all before it adds new ones.
    ///
    /// - Parameters:
    ///   - map: The map's name without folder and extension.
    ///   - text: The map's own list of entities.
    ///   - spawnPoint: The name of the place where the players arrive, or an empty string for the usual one.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map can't be played.
    mutating func spawnEntities(
        ofMap map: String, text: String, spawnPoint: String, in engine: inout some GameEngine
    ) throws(EngineError)

    /// Decides whether a player may join (`ClientConnect`).
    ///
    /// - Parameters:
    ///   - player: The entity that the player gets.
    ///   - userInfo: What the player's machine says of the player. The game may change it, and gives its reason for a
    ///     refusal under the key `rejmsg`.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the player may join.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func connect(
        _ player: EntityNumber, userInfo: inout InfoString, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool

    /// Puts a player into the map (`ClientBegin`).
    ///
    /// - Parameters:
    ///   - player: The player's entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func begin(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError)

    /// Takes over changed settings of a player, such as the name (`ClientUserinfoChanged`).
    ///
    /// - Parameters:
    ///   - userInfo: The settings, which the game may change.
    ///   - player: The player's entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func update(
        _ userInfo: inout InfoString, of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError)

    /// Takes a player out of the map (`ClientDisconnect`).
    ///
    /// - Parameters:
    ///   - player: The player's entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func disconnect(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError)

    /// Carries out a command that a player typed (`ClientCommand`).
    ///
    /// Its words are in ``GameEngine/commandLine``.
    ///
    /// - Parameters:
    ///   - player: The player's entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func runCommand(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError)

    /// Moves a player by one command (`ClientThink`).
    ///
    /// - Parameters:
    ///   - player: The player's entity.
    ///   - command: The keys, the view and how long they lasted.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func move(
        _ player: EntityNumber, by command: UserCommand, in engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets a tenth of a second pass (`RunFrame`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func runFrame(in engine: inout some GameEngine) throws(EngineError)

    /// Carries out the command `sv` of the server's console (`ServerCommand`).
    ///
    /// Its words are in ``GameEngine/commandLine``.
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func runServerCommand(in engine: inout some GameEngine) throws(EngineError)

    // MARK: Saved games

    /// What a saved game keeps for all levels.
    associatedtype SessionSave: Codable & Sendable

    /// A level as it is kept.
    associatedtype LevelSave: Codable & Sendable

    /// Returns what all levels share: the objectives and the players (`WriteGame`).
    ///
    /// - Parameters:
    ///   - isAutosave: `true` if the players have only just come to the level.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The state.
    mutating func savedSession(isAutosave: Bool, in engine: inout some GameEngine) -> SessionSave

    /// Returns everything in the level (`WriteLevel`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Returns: The level.
    func savedLevel(in engine: inout some GameEngine) -> LevelSave

    /// Returns whether a saved game can be put back, which the server asks before it ends the game that runs.
    ///
    /// - Parameters:
    ///   - session: What all levels share.
    ///   - playerCount: How many players the saved game's settings allow.
    /// - Returns: `true` if it can.
    func accepts(_ session: SessionSave, playerCount: Int) -> Bool

    /// Returns whether a level can be put back.
    ///
    /// - Parameters:
    ///   - level: The level.
    ///   - session: What it shares with the other levels of its saved game, or `nil` for the game that runs.
    /// - Returns: `true` if it can.
    func accepts(_ level: LevelSave, with session: SessionSave?) -> Bool

    /// Puts back what all levels share, once the game has started (`ReadGame`).
    ///
    /// - Parameters:
    ///   - session: The state, which ``accepts(_:playerCount:)`` has passed.
    ///   - engine: What the game can ask of the server.
    mutating func restore(_ session: SessionSave, in engine: inout some GameEngine)

    /// Puts a level back in place of the one that was just made from the same map (`ReadLevel`).
    ///
    /// - Parameters:
    ///   - level: The level, which ``accepts(_:with:)`` has passed.
    ///   - isReturn: `true` if the players come back from another level, `false` if a saved game is loaded.
    ///   - engine: What the game can ask of the server.
    mutating func restore(_ level: LevelSave, isReturn: Bool, in engine: inout some GameEngine)
}
