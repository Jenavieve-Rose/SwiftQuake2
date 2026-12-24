// SPDX-License-Identifier: GPL-2.0-or-later
// monsterinfo_t and AS_ of id's game/g_local.h.
public import Quake2Foundation

/// What a monster remembers from frame to frame (`monsterinfo_t`).
///
/// ``kind`` says which ``Monster`` it is, and ``move`` which of that monster's moves it makes. The rest is what the
/// shared part of the monsters' minds keeps: whom it has seen, where, and when it may attack again. Exploding boxes use
/// ``flags`` too, since they are pushed like monsters.
///
/// ```swift
/// world[box].monster.flags = .staysOnLevel
/// ```
public struct MonsterState: Sendable, Hashable, Codable {
    /// Which monster it is, or `nil` for everything that isn't one.
    public var kind: MonsterKind?

    /// The move that it makes (`currentmove`).
    public var move: MoveName?

    /// The picture of the move that it shows next, or 0 for the one that follows (`nextframe`).
    public var nextFrame: UInt16 = 0

    /// How much larger its steps are than its tables say (`scale`).
    public var scale: Float = 0

    /// What it is doing and how (`aiflags`).
    public var flags: MonsterFlags = []

    /// Until when it stands still, ducks or keeps firing (`pausetime`).
    public var pauseEnd: Float = 0

    /// When it is next heard while it has nothing to do (`idle_time`).
    public var nextIdleSound: Float = 0

    /// When it may attack from afar again (`attack_finished`).
    public var nextAttack: Float = 0

    /// How it goes for its enemy (`attack_state`).
    public var attackStyle = AttackStyle.undecided

    /// Whether it goes around its enemy to the left (`lefty`).
    public var circlesLeft = false

    /// Until when other monsters near it notice a player from behind as well (`show_hostile`).
    ///
    /// id keeps the time in whole seconds, so that the alarm often ends a little early. ``raiseAlarm(at:)`` sets it.
    public private(set) var alarmEnd: Int32 = 0

    /// Where it last saw its enemy, or the place on the trail for which it is making (`last_sighting`).
    public var lastSighting = SIMD3<Float>.zero

    /// Where it wanted to go before it had to go around a corner (`saved_goal`).
    public var savedGoal = SIMD3<Float>.zero

    /// Until when it surely goes on searching, or 0 once it has given up (`search_time`).
    public var searchEnd: Float = 0

    /// When its enemy was at ``lastSighting`` (`trail_time`).
    public var trailTime: Float = 0

    /// How often it had been linked when it last looked for the ground (`linkcount`).
    public var linkCount = 0

    /// Which power armour it has (`power_armor_type`).
    public var powerArmor = PowerArmor.none

    /// How much is left of its power armour (`power_armor_power`).
    public var powerArmorCharge: Int32 = 0

    /// Its box when it appeared, for which a medic needs room to bring it back to life (bug B-9.15).
    public var livingBox = BoundingBox.point

    /// When a medic may try again to bring it back to life (bug B-9.15).
    public var nextRevival: Float = 0

    /// Creates a monster that remembers nothing.
    public init() {}

    /// Lets the monsters near this one wake up for a second.
    ///
    /// - Parameter time: The level's time in seconds.
    public mutating func raiseAlarm(at time: Float) {
        alarmEnd = Int32(truncatingLikeX86: Double(time + 1))
    }
}

/// How a monster goes for its enemy (`AS_`).
///
/// ```swift
/// world[tank].monster.attackStyle = .missile
/// ```
public enum AttackStyle: Int32, Sendable, Codable {
    /// It hasn't decided yet.
    case undecided

    /// It runs straight at the enemy (`AS_STRAIGHT`).
    case straight

    /// It goes around the enemy (`AS_SLIDING`).
    case sliding

    /// It turns to the enemy and hits (`AS_MELEE`).
    case melee

    /// It turns to the enemy and shoots (`AS_MISSILE`).
    case missile
}

/// The name of a monster's move, which is id's name for the table (`mmove_t`).
///
/// Only the ``Monster`` whose move it is knows what the name means. Saved games hold the name.
///
/// ```swift
/// world[number].monster.move  // berserk_move_run1
/// ```
public struct MoveName: RawRepresentable, Sendable, Hashable, Codable {
    /// id's name.
    public let rawValue: String

    /// Creates a name.
    ///
    /// - Parameter rawValue: id's name.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}
