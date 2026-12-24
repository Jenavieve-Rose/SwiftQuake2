// SPDX-License-Identifier: GPL-2.0-or-later
// What WriteGame and WriteLevel of id's game/g_save.c put into their files.
public import Quake2Foundation
public import Quake2Networking

/// What a saved game keeps for all levels: the objectives, the flags between levels and the players (`WriteGame`).
///
/// ``GameModule/savedSession(isAutosave:in:)`` makes one, and ``GameModule/restore(_:in:)`` puts it back into a game
/// that has started. The server encodes it into its own file.
///
/// ```swift
/// let session = game.savedSession(isAutosave: false, in: &engine)
/// ```
public struct SavedSession: Sendable, Codable {
    /// What the game remembers from level to level.
    public var session: SessionState

    /// The game's part of each player.
    public var players: [PlayerRecord]

    /// The part of each player that the server shares.
    public var sharedPlayers: [SharedPlayer]
}

/// Everything in a level (`WriteLevel`).
///
/// It serves two ends. When the players leave a level of a unit, it keeps the level for their return. In a saved game
/// it holds the level that goes on, and then ``leftovers`` and ``links`` count too, so that it goes on exactly as it
/// would have without the save.
///
/// ```swift
/// let level = game.savedLevel(in: &engine)
/// ```
public struct SavedLevel: Sendable, Codable {
    /// The level's own values.
    public var level: LevelState

    /// The generation of every place up to the last one used, which the references among the entities rely on.
    public var generations: [UInt32]

    /// When each of those places became free, or 0.
    public var freeTimes: [Float]

    /// The entities.
    public var entities: [SavedEntity]

    /// The entities that others can bump into or touch, in the order in which the world finds them.
    public var links: [EntityNumber]

    /// What id's game kept outside the level.
    public var leftovers: SavedLeftovers
}

/// An entity in a saved level (`WriteEdict`).
///
/// ```swift
/// let player = level.entities.first { $0.number.index == 1 }
/// ```
public struct SavedEntity: Sendable, Codable {
    /// Its place in the list.
    public var number: EntityNumber

    /// The part that the server shares.
    public var shared: SharedEntity

    /// The part that only the game knows.
    public var own: GameEntity
}

/// What id's game kept in variables that no file held, so that a loaded game went on a little differently (bug B-9.21).
///
/// A level that the players return to within a unit leaves these as they are.
public struct SavedLeftovers: Sendable, Codable {
    /// The game's random numbers.
    var random: GameRandom

    /// The map's keys that belong to no field.
    var spawnKeys: SpawnKeys

    /// What the last monster that looked for its enemy saw.
    var enemyView: EnemyView

    /// How many frames of quad damage are left for the player whose frame it is.
    var quadFramesLeft: Int32

    /// Which cry of pain comes next.
    var painCount: Int

    /// Which way to die comes next.
    var deathCount: Int

    /// What killed the last player.
    var causeOfDeath: CauseOfDeath

    /// The number of the sound of someone whom the wind carries (`windsound`).
    var windSound: SoundIndex

    /// The number of the model of a small piece of flesh (`sm_meat_index`).
    var smallMeatModel: ModelIndex
}
