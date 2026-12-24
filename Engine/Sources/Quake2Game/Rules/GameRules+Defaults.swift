// SPDX-License-Identifier: GPL-2.0-or-later
public import Quake2Foundation
public import Quake2Networking

// What rules do that add nothing.
extension GameRules {
    /// Leaves the kind to the base game.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - className: The name.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false`.
    /// - Throws: `EngineError` if the level can't go on.
    public func spawn(
        _ number: EntityNumber, _ className: String, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) -> Bool { false }

    /// Knows no monster.
    ///
    /// - Parameter kind: Which monster.
    /// - Returns: `nil`.
    public func monster(_ kind: AddedAction) -> (any Monster.Type)? { nil }

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - action: What it does.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func think(
        _ number: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - other: What touches it.
    ///   - contact: Where it touches it, or `nil`.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func touch(
        _ number: EntityNumber, by other: EntityNumber, contact: Contact?, _ action: AddedAction,
        world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - other: What sets it off.
    ///   - activator: Whoever began it.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func use(
        _ number: EntityNumber, by other: EntityNumber?, activator: EntityNumber?, _ action: AddedAction,
        world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - other: What is in its way.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func block(
        _ number: EntityNumber, by other: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func endMove(
        of number: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - hit: The hit.
    ///   - damage: How much health it cost.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - hit: The hit that killed it.
    ///   - damage: How much health it cost.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - number: The entity that is the item.
    ///   - player: The player.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false`.
    /// - Throws: `EngineError` if the level can't go on.
    public func pickUp(
        _ number: EntityNumber, by player: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) -> Bool { false }

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func thinkWithWeapon(
        of player: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func fireWeapon(
        of player: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - item: The item.
    ///   - player: Who uses it.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func useItem(
        _ item: ItemIndex, by player: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - item: The item.
    ///   - player: The player.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public func dropItem(
        _ item: ItemIndex, by player: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {}
}

/// The rules of the base game, to which nothing is added.
///
/// ```swift
/// let world = GameWorld(rules: BaseRules())
/// ```
public struct BaseRules: GameRules {
    /// Creates the rules.
    public init() {}
}
