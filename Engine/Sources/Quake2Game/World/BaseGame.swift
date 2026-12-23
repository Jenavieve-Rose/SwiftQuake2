public import Quake2Collision
// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
public import Quake2Foundation
public import Quake2Networking

/// The game itself, as the server runs it: `baseq2`, or a mission pack that adds its own rules.
///
/// Its state is in one value, ``GameWorld``, whose extensions hold the rules.
///
/// ```swift
/// let server = GameServer(game: BaseGame(), …)
/// ```
public struct BaseGame: GameModule {
    /// The state of the game.
    public package(set) var world: GameWorld

    /// Creates a game.
    ///
    /// - Parameter rules: What a mission pack adds to the rules.
    public init(rules: any GameRules = BaseRules()) {
        world = GameWorld(rules: rules)
    }

    // MARK: What the server asks

    /// Prepares the game before its first map (`Init`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the game can't start.
    public mutating func start(in engine: inout some GameEngine) throws(EngineError) {
        world.start(in: &engine)
    }

    /// Ends the game (`Shutdown`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    public mutating func shutDown(in engine: inout some GameEngine) {
        engine.log("==== ShutdownGame ====\n")
    }

    /// Fills a new map with its entities (`SpawnEntities`).
    ///
    /// - Parameters:
    ///   - map: The map's name without folder and extension.
    ///   - text: The map's own list of entities.
    ///   - spawnPoint: The name of the place where the players arrive, or an empty string for the usual one.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map can't be played.
    public mutating func spawnEntities(
        ofMap map: String, text: String, spawnPoint: String, in engine: inout some GameEngine
    ) throws(EngineError) {
        try world.spawnEntities(ofMap: map, text: text, spawnPoint: spawnPoint, in: &engine)
    }

    /// Decides whether a player may join (`ClientConnect`).
    ///
    /// - Parameters:
    ///   - player: The entity that the player gets.
    ///   - userInfo: What the player's machine says of the player. The game may change it, and gives its reason for a
    ///     refusal under the key `rejmsg`.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the player may join.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func connect(
        _ player: EntityNumber, userInfo: inout InfoString, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        world.connect(player, settings: &userInfo, in: &engine)
    }

    /// Puts a player into the map (`ClientBegin`).
    ///
    /// - Parameters:
    ///   - player: The player's entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func begin(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try world.begin(player, in: &engine)
    }

    /// Takes over changed settings of a player, such as the name (`ClientUserinfoChanged`).
    ///
    /// - Parameters:
    ///   - userInfo: The settings, which the game may change.
    ///   - player: The player's entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func update(
        _ userInfo: inout InfoString, of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        world.takeOver(&userInfo, of: player, in: &engine)
    }

    /// Takes a player out of the map (`ClientDisconnect`).
    ///
    /// - Parameters:
    ///   - player: The player's entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func disconnect(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        world.disconnect(player, in: &engine)
    }

    /// Carries out a command that a player typed (`ClientCommand`).
    ///
    /// Its words are in ``GameEngine/commandLine``.
    ///
    /// - Parameters:
    ///   - player: The player's entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func runCommand(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try world.runCommand(of: player, in: &engine)
    }

    /// Moves a player by one command (`ClientThink`).
    ///
    /// - Parameters:
    ///   - player: The player's entity.
    ///   - command: The keys, the view and how long they lasted.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func move(
        _ player: EntityNumber, by command: UserCommand, in engine: inout some GameEngine
    ) throws(EngineError) {
        try world.move(player, by: command, in: &engine)
    }

    /// Lets a tenth of a second pass (`RunFrame`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func runFrame(in engine: inout some GameEngine) throws(EngineError) {
        try world.runFrame(in: &engine)
    }

    /// Carries out the command `sv` of the server's console (`ServerCommand`).
    ///
    /// Its words are in ``GameEngine/commandLine``.
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func runServerCommand(in engine: inout some GameEngine) throws(EngineError) {
        world.runServerCommand(in: &engine)
    }
}
