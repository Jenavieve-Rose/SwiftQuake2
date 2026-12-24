// SPDX-License-Identifier: GPL-2.0-or-later
// The global variables of id's game (g_main.c), and G_InitEdict, G_Spawn and G_FreeEdict of g_utils.c.
public import Quake2Foundation
public import Quake2Networking

/// Everything that the game knows of the map, its entities and its players.
///
/// The server's engine holds the shared part of each entity, and the world the private one, under the same number.
/// Whatever the world does, it does in the order of id's code, on one thread: the state after a frame and the number
/// of random numbers taken are the reference's.
///
/// ```swift
/// let crate = try world.spawn(in: &engine)
/// world[crate].className = "misc_explobox"
/// engine[crate].solidity = .box
/// ```
public struct GameWorld: Sendable {
    /// How many places after the players' are kept for their bodies (`BODY_QUEUE_SIZE`).
    public static let bodyCount = 8

    /// The map that is played.
    public var level = LevelState()

    /// What lasts from map to map.
    public var session = SessionState()

    /// The game's random numbers.
    public var random = GameRandom()

    /// The private part of every entity.
    private var entities: [GameEntity] = []

    /// What the game keeps of each player.
    public var players: [PlayerRecord] = []

    /// The items of the game.
    public var items = ItemCatalogue()

    /// What the map says about the entity that was made last (`st`).
    public var spawnKeys = SpawnKeys()

    /// What the monster that decided last knows of its enemy (`enemy_vis`, `enemy_range` and `enemy_yaw`).
    var enemyView = EnemyView()

    /// The sound of wind on which a player flies (`windsound`).
    var windSound = SoundIndex.none

    /// How many frames of quadruple damage a dropped one still has, or 0 for the usual (`quad_drop_timeout_hack`).
    var quadFramesLeft: Int32 = 0

    /// The addresses that may not join, or the only ones that may (`ipfilters`).
    var addressFilters = AddressFilterList()

    /// Which of the three ways to be hurt was shown last (`i` in `P_DamageFeedback`).
    var painCount = 0

    /// Which of the three ways to die was shown last (`i` in `player_die`).
    var deathCount = 0

    /// How the last one hurt was hurt (`meansOfDeath`).
    public var causeOfDeath = CauseOfDeath.unknown

    /// Whether the players have their own part of each frame.
    ///
    /// Only the comparisons of Phase 7 turn it off, whose reference leaves that part out too (design doc, D-24).
    var runsPlayers = true

    /// Whether the monsters of a map are there.
    ///
    /// Only the comparisons of Phase 7 turn it off, whose reference leaves them out too (design doc, D-24).
    var hasMonsters = true

    /// The model of a small lump of meat, which lies down when it lands (`sm_meat_index`).
    public var smallMeatModel = ModelIndex.none

    /// What a mission pack adds to the rules.
    public let rules: any GameRules

    /// Creates the state of a game without a level.
    ///
    /// - Parameter rules: What a mission pack adds to the rules.
    public init(rules: any GameRules = BaseRules()) {
        self.rules = rules
    }

    /// Accesses the private part of an entity.
    ///
    /// - Parameter number: The entity.
    public subscript(number: EntityNumber) -> GameEntity {
        get { entities[number.index] }
        _modify { yield &entities[number.index] }
    }

    /// Accesses the record of a player, or `nil` for an entity that isn't a player's (`client`).
    ///
    /// Setting a record of an entity that isn't a player's changes nothing.
    ///
    /// - Parameter number: The entity.
    public subscript(player number: EntityNumber) -> PlayerRecord? {
        get { isPlayer(number) ? players[number.index - 1] : nil }
        set {
            guard let newValue, isPlayer(number) else { return }
            players[number.index - 1] = newValue
        }
    }

    /// Returns whether an entity is one of the players' (`client` isn't null).
    ///
    /// - Parameter number: The entity.
    /// - Returns: `true` for the places after the world's, one for each player that the game can have.
    public func isPlayer(_ number: EntityNumber) -> Bool {
        1...session.maximumPlayers ~= number.index
    }

    /// Empties every place, for a new map.
    ///
    /// - Parameter engine: What the game can ask of the server.
    mutating func removeAllEntities(in engine: inout some GameEngine) {
        entities = Array(repeating: GameEntity(), count: session.maximumEntities)
        for index in 0..<session.maximumEntities {
            guard let number = EntityNumber(index) else { break }
            clear(number, in: &engine)
        }
    }

    /// Finds a free place for a new entity (`G_Spawn`).
    ///
    /// A place that was given up less than half a second ago is passed over, because the players' machines would take
    /// the new entity for the old one. In the first two seconds of a map that doesn't matter.
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Returns: The new entity, of which nothing is set but that it is there.
    /// - Throws: `EngineError.drop` if the game is full.
    public mutating func spawn(in engine: inout some GameEngine) throws(EngineError) -> EntityNumber {
        let first = session.maximumPlayers + 1
        for index in first..<max(first, engine.entityCount) {
            guard let number = EntityNumber(index), !engine[number].isInUse else { continue }
            let freeTime = entities[index].freeTime
            if freeTime < 2 || Double(level.time - freeTime) > 0.5 {
                prepare(number, in: &engine)
                return number
            }
        }
        let next = max(first, engine.entityCount)
        guard next < session.maximumEntities, let number = EntityNumber(next) else {
            throw .drop("ED_Alloc: no free edicts")
        }
        engine.entityCount = next + 1
        prepare(number, in: &engine)
        return number
    }

    /// Takes an entity out of the game (`G_FreeEdict`).
    ///
    /// Those of the players and their bodies only leave the map, and keep everything else.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    public mutating func free(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine.unlink(number)
        guard number.index > session.maximumPlayers + Self.bodyCount else { return }
        clear(number, in: &engine)
        entities[number.index].className = "freed"
        entities[number.index].freeTime = level.time
    }

    /// Empties a place, so that references to what was in it lead nowhere.
    ///
    /// - Parameters:
    ///   - number: The place.
    ///   - engine: What the game can ask of the server.
    mutating func clear(_ number: EntityNumber, in engine: inout some GameEngine) {
        let generation = engine[number].generation
        engine[number] = SharedEntity(number: number)
        engine[number].generation = generation &+ 1
        entities[number.index] = GameEntity()
    }

    /// Marks a place as used (`G_InitEdict`).
    ///
    /// - Parameters:
    ///   - number: The place.
    ///   - engine: What the game can ask of the server.
    mutating func prepare(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].isInUse = true
        entities[number.index].className = "noclass"
        entities[number.index].gravity = 1
    }
}
