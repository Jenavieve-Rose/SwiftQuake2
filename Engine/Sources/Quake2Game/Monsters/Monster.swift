// SPDX-License-Identifier: GPL-2.0-or-later
// The functions that id's game stores in monsterinfo_t of g_local.h, and M_MoveFrame of g_monster.c.
public import Quake2Foundation
public import Quake2Networking

/// A type that knows how one kind of monster behaves.
///
/// Its functions are id's of one file, such as `m_berserk.c`; what they change is all in the world. The shared part of
/// the monsters' minds calls ``stand(_:world:engine:)``, ``run(_:world:engine:)`` and the others when it has decided
/// what comes next, and they begin a ``Move``. The move's pictures then lead to ``perform(_:by:world:engine:)``.
///
/// A mission pack adds a kind with a type of its own and ``GameRules/monster(_:)``.
///
/// ```swift
/// let kind: any Monster.Type = Berserk.self
/// try kind.run(number, world: &world, engine: &engine)
/// ```
public protocol Monster {
    /// The moves of the monster. The raw values are id's names.
    associatedtype Move: RawRepresentable<String>, CaseIterable, Equatable, Sendable

    /// What the monster does in some pictures of its moves. The raw values are id's names.
    associatedtype Act: RawRepresentable<String>, CaseIterable, Sendable

    /// What the monster can do apart from standing, walking and running.
    static var abilities: MonsterAbilities { get }

    /// How much larger the monster's steps are than its tables say (`MODEL_SCALE`).
    static var scale: Float { get }

    /// Returns the pictures of a move.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act>

    /// Does what a picture of a move asks for (`thinkfunc` and `endfunc`).
    ///
    /// - Parameters:
    ///   - act: What the monster does.
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets the monster stand (`stand`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func stand(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets the monster walk (`walk`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets the monster go for its enemy (`run`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets the monster be heard while it stands about, if it has ``MonsterAbilities/idles`` (`idle`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func idle(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets the monster be heard while it walks about, if it has ``MonsterAbilities/searches`` (`search`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func search(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets the monster attack from afar, if it has ``MonsterAbilities/shoots`` (`attack`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets the monster hit an enemy within reach, if it has ``MonsterAbilities/hits`` (`melee`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func hit(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets the monster show that it has seen its enemy (`sight`).
    ///
    /// - Parameters:
    ///   - number: The monster, which has an enemy.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets the monster dodge a shot that is on its way (`dodge`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - attacker: The player who fired.
    ///   - time: In how many seconds the shot is there.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func dodge(
        _ number: EntityNumber, shotOf attacker: EntityNumber, after time: Float, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError)

    /// Decides whether the monster attacks an enemy whom it sees (`checkattack`).
    ///
    /// - Parameters:
    ///   - number: The monster, which has an enemy.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it attacks, and doesn't run on.
    /// - Throws: `EngineError` if the level can't go on.
    static func decideAttack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) -> Bool

    /// Lets the monster feel that it was hurt (`pain`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - hit: The hit.
    ///   - damage: How much health it cost.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)

    /// Lets the monster die (`die`).
    ///
    /// - Parameters:
    ///   - number: The monster, whose health is used up. It can be dead already.
    ///   - hit: The hit that killed it.
    ///   - damage: How much health it cost.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError)
}

/// What a monster can do apart from standing, walking and running.
///
/// The shared part of the monsters' minds asks before it takes a random number for an ability.
///
/// ```swift
/// static let abilities: MonsterAbilities = [.hits, .searches]
/// ```
public struct MonsterAbilities: OptionSet, Sendable {
    /// The abilities as bits.
    public let rawValue: Int

    /// Creates abilities from bits.
    ///
    /// - Parameter rawValue: The bits.
    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// It is heard while it stands about (`idle`).
    public static let idles = MonsterAbilities(rawValue: 1)

    /// It is heard while it walks about (`search`).
    public static let searches = MonsterAbilities(rawValue: 2)

    /// It attacks from afar (`attack`).
    public static let shoots = MonsterAbilities(rawValue: 4)

    /// It hits an enemy within reach (`melee`).
    public static let hits = MonsterAbilities(rawValue: 8)
}
