// SPDX-License-Identifier: GPL-2.0-or-later
public import Quake2Foundation
public import Quake2Networking

/// What a mission pack adds to the rules of the game.
///
/// The pack gives numbers to its own actions (``AddedAction``), puts them into entities and items, and is called when
/// they are due. It can also make new kinds of entity, or make a kind of the base game in another way. Everything that
/// the pack has to remember belongs into the world, not into the rules. Each function has a default that does nothing.
///
/// ```swift
/// struct TeslaRules: GameRules {
///     func think(
///         _ number: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
///     ) throws(EngineError) {
///         world.free(number, in: &engine)
///     }
/// }
/// ```
public protocol GameRules: Sendable {
    /// Makes an entity what its class name says.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - className: The name. Items never come here.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` to leave the kind to the base game.
    /// - Throws: `EngineError` if the level can't go on.
    func spawn(
        _ number: EntityNumber, _ className: String, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) -> Bool

    /// Does what an entity has planned.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - action: What it does.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func think(
        _ number: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets something touch an entity.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - other: What touches it.
    ///   - contact: Where it touches it, or `nil`.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func touch(
        _ number: EntityNumber, by other: EntityNumber, contact: Contact?, _ action: AddedAction,
        world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError)

    /// Sets off an entity.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - other: What sets it off.
    ///   - activator: Whoever began it.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func use(
        _ number: EntityNumber, by other: EntityNumber?, activator: EntityNumber?, _ action: AddedAction,
        world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError)

    /// Tells a mover that something is in its way.
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - other: What is in its way.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func block(
        _ number: EntityNumber, by other: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError)

    /// Tells a mover that it has come to its end.
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func endMove(
        of number: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Tells an entity that it was hurt.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - hit: The hit.
    ///   - damage: How much health it cost.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError)

    /// Returns how a monster behaves that the pack brings.
    ///
    /// - Parameter kind: Which monster, a number that the pack gave it.
    /// - Returns: The type with its functions, or `nil` if there is no such monster.
    func monster(_ kind: AddedAction) -> (any Monster.Type)?

    /// Lets an entity die.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - hit: The hit that killed it.
    ///   - damage: How much health it cost.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets a player pick up an item.
    ///
    /// - Parameters:
    ///   - number: The entity that is the item.
    ///   - player: The player.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the player took it.
    /// - Throws: `EngineError` if the level can't go on.
    func pickUp(
        _ number: EntityNumber, by player: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) -> Bool

    /// Lets a player use an item.
    ///
    /// - Parameters:
    ///   - item: The item.
    ///   - player: The player.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func useItem(
        _ item: ItemIndex, by player: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets a player drop an item.
    ///
    /// - Parameters:
    ///   - item: The item.
    ///   - player: The player.
    ///   - action: What happens.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func dropItem(
        _ item: ItemIndex, by player: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError)

    /// Moves a weapon of the pack on by one picture.
    ///
    /// - Parameters:
    ///   - player: The player who holds it.
    ///   - action: The weapon.
    ///   - world: The state of the game.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func thinkWithWeapon(
        of player: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets a weapon of the pack do what it does in this picture of firing.
    ///
    /// - Parameters:
    ///   - player: The player who holds it.
    ///   - action: The weapon.
    ///   - world: The state of the game.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    func fireWeapon(
        of player: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)
}
