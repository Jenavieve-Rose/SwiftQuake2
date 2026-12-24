// SPDX-License-Identifier: GPL-2.0-or-later
// level_locals_t and game_locals_t of id's game/g_local.h.

/// What the game knows of the map that is played, which starts anew with every map (`level_locals_t`).
///
/// ```swift
/// world[door].nextThink = world.level.time(after: 3)
/// ```
public struct LevelState: Sendable, Codable {
    /// How many seconds a frame lasts (`FRAMETIME`).
    public static let frameTime = 0.1

    /// How many frames have run.
    public var frameNumber: Int32 = 0

    /// How many seconds the level has lasted.
    public var time: Float = 0

    /// The name that players read (`level_name`).
    public var title = ""

    /// The name of the map's file, without folder and extension (`mapname`).
    public var mapName = ""

    /// The map that follows when the frags or minutes are used up (`nextmap`).
    public var nextMap = ""

    /// When the pause between two maps began, or 0 while the map is played (`intermissiontime`).
    public var intermissionStart: Float = 0

    /// The map to change to (`changemap`).
    public var exitMap: String?

    /// A Boolean value that indicates whether a player wants to go on to the next map (`exitintermission`).
    public var leavesIntermission = false

    /// Where the players' eyes are during the pause between two maps (`intermission_origin`).
    public var intermissionOrigin = SIMD3<Float>.zero

    /// Where the players look during the pause (`intermission_angle`).
    public var intermissionAngles = SIMD3<Float>.zero

    /// Which of the bodies' places is used next (`body_que`).
    public var nextBody = 0

    /// The marks that a player leaves behind, which monsters follow (`trail`).
    public var trail = PlayerTrail()

    /// What monsters hear: the last noise of a player or a weapon (`sound_entity`).
    public var noise = HeardNoise()

    /// What monsters hear of shots that hit something (`sound2_entity`).
    public var impactNoise = HeardNoise()

    /// The player that monsters look for in this frame (`sight_client`).
    public var sightClient: EntityReference?

    /// The monster that saw a player last, for the others that see it (`sight_entity`).
    public var alarm = MonsterAlarm()

    /// The picture for the health (`pic_health`).
    public var healthPicture: UInt8 = 0

    /// How many secrets the map has.
    public var secretCount: Int32 = 0

    /// How many secrets were found.
    public var foundSecretCount: Int32 = 0

    /// How many goals the map has.
    public var goalCount: Int32 = 0

    /// How many goals were reached.
    public var reachedGoalCount: Int32 = 0

    /// How many monsters the map has.
    public var monsterCount: Int32 = 0

    /// How many monsters were killed.
    public var killedMonsterCount: Int32 = 0

    /// The entity whose turn it is in this frame (`current_entity`).
    public var currentEntity: EntityReference?

    /// How many power cubes the map has, which tells them apart in co-operative games (`power_cubes`).
    public var powerCubeCount: Int32 = 0

    /// Creates a level that hasn't begun.
    public init() {}

    /// Returns the time a while from now, as id's code works it out.
    ///
    /// The sum is made in double precision and rounded once.
    ///
    /// - Parameter seconds: How long from now.
    /// - Returns: The time in seconds of the level.
    public func time(after seconds: Double) -> Float {
        Float(Double(time) + seconds)
    }
}

/// The last noise of a kind that monsters can hear (`sound_entity` and `sound_entity_framenum`).
///
/// ```swift
/// world.level.noise = HeardNoise(source: source, frame: world.level.frameNumber)
/// ```
public struct HeardNoise: Sendable, Hashable, Codable {
    /// The entity that marks where the noise was, or `nil` if there hasn't been one.
    public var source: EntityReference?

    /// The frame in which it was heard.
    public var frame: Int32

    /// Creates a noise.
    ///
    /// - Parameters:
    ///   - source: The entity that marks where the noise was, or `nil` for none.
    ///   - frame: The frame in which it was heard.
    public init(source: EntityReference? = nil, frame: Int32 = 0) {
        self.source = source
        self.frame = frame
    }
}

/// A monster that has seen a player, and when.
///
/// ```swift
/// level.alarm = MonsterAlarm(source: engine.reference(to: guardsman), frame: level.frameNumber)
/// ```
public struct MonsterAlarm: Sendable, Hashable, Codable {
    /// The monster (`sight_entity`), or `nil` if none has seen anyone.
    public var source: EntityReference?

    /// The frame in which it saw the player (`sight_entity_framenum`).
    public var frame: Int32

    /// Creates an alarm.
    ///
    /// - Parameters:
    ///   - source: The monster, or `nil`.
    ///   - frame: The frame.
    public init(source: EntityReference? = nil, frame: Int32 = 0) {
        self.source = source
        self.frame = frame
    }
}

/// What the game knows from its first map to its last (`game_locals_t`).
///
/// ```swift
/// world.session.crossLevelFlags |= 1
/// ```
public struct SessionState: Sendable, Codable {
    /// The bits of ``crossLevelFlags`` that triggers of one map set for another (`SFL_CROSS_TRIGGER_MASK`).
    public static let crossTriggerMask: Int32 = 0xFF

    /// The first text of the mission computer (`helpmessage1`).
    public var primaryObjective = ""

    /// The second text of the mission computer (`helpmessage2`).
    public var secondaryObjective = ""

    /// How often the mission texts have changed (`helpchanged`).
    public var objectiveChangeCount: Int32 = 0

    /// The name of the place where players arrive (`spawnpoint`).
    public var spawnPoint = ""

    /// The most players.
    public var maximumPlayers = 1

    /// The most entities.
    public var maximumEntities = 1024

    /// What was set off on other maps of the unit (`serverflags`).
    public var crossLevelFlags: Int32 = 0

    /// Whether the players' belongings come from a saved game or the map before (`autosaved`).
    public var isAutosaved = false

    /// Creates a game that hasn't begun.
    public init() {}
}
