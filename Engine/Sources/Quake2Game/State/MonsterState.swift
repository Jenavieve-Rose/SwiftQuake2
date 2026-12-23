// SPDX-License-Identifier: GPL-2.0-or-later
// monsterinfo_t and AI_ of id's game/g_local.h.

/// What a monster remembers from frame to frame (`monsterinfo_t`).
///
/// Exploding boxes use ``flags`` too, since they are pushed like monsters. Phase 9 adds the rest with the monsters.
///
/// ```swift
/// world[box].monster.flags = .staysOnLevel
/// ```
public struct MonsterState: Sendable, Hashable {
    /// What it is doing and how.
    public var flags: MonsterFlags = []

    /// Until when it stands still (`pausetime`).
    public var pauseEnd: Float = 0

    /// Which power armour it has (`power_armor_type`).
    public var powerArmor = PowerArmor.none

    /// How much is left of its power armour (`power_armor_power`).
    public var powerArmorCharge: Int32 = 0

    /// Creates a monster that remembers nothing.
    public init() {}
}

/// What a monster is doing and how (`aiflags`).
///
/// ```swift
/// world[guardsman].monster.flags.insert(.standsGround)
/// ```
public struct MonsterFlags: OptionSet, Sendable, Hashable {
    /// The flags as id's number.
    public let rawValue: Int32

    /// Creates flags from id's number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// It stays where it is and shoots (`AI_STAND_GROUND`).
    public static let standsGround = MonsterFlags(rawValue: 1)

    /// It stays where it is for now (`AI_TEMP_STAND_GROUND`).
    public static let standsGroundForNow = MonsterFlags(rawValue: 2)

    /// It goes to where it heard something (`AI_SOUND_TARGET`).
    public static let followsSound = MonsterFlags(rawValue: 4)

    /// It has lost sight of its enemy (`AI_LOST_SIGHT`).
    public static let hasLostSight = MonsterFlags(rawValue: 8)

    /// It goes to where it last saw its enemy (`AI_PURSUIT_LAST_SEEN`).
    public static let goesToLastSighting = MonsterFlags(rawValue: 0x10)

    /// It follows its enemy's trail (`AI_PURSUE_NEXT`).
    public static let followsTrail = MonsterFlags(rawValue: 0x20)

    /// It goes around a corner (`AI_PURSUE_TEMP`).
    public static let goesAroundCorner = MonsterFlags(rawValue: 0x40)

    /// It keeps its picture (`AI_HOLD_FRAME`).
    public static let holdsFrame = MonsterFlags(rawValue: 0x80)

    /// It is on the players' side (`AI_GOOD_GUY`).
    public static let isFriend = MonsterFlags(rawValue: 0x100)

    /// It goes on hitting the dead (`AI_BRUTAL`).
    public static let isBrutal = MonsterFlags(rawValue: 0x200)

    /// It can't climb steps (`AI_NOSTEP`).
    public static let staysOnLevel = MonsterFlags(rawValue: 0x400)

    /// It ducks (`AI_DUCKED`).
    public static let isDucking = MonsterFlags(rawValue: 0x800)

    /// It runs to the place where it wants to fight (`AI_COMBAT_POINT`).
    public static let runsToCombatPoint = MonsterFlags(rawValue: 0x1000)

    /// It heals others (`AI_MEDIC`).
    public static let isMedic = MonsterFlags(rawValue: 0x2000)

    /// It is being brought back to life (`AI_RESURRECTING`).
    public static let isBeingRevived = MonsterFlags(rawValue: 0x4000)
}

/// The kinds of power armour (`POWER_ARMOR_`).
///
/// ```swift
/// let kind = world.powerArmor(of: player)
/// ```
public enum PowerArmor: Int32, Sendable {
    /// None, or it is off (`POWER_ARMOR_NONE`).
    case none

    /// The screen, which protects only from the front (`POWER_ARMOR_SCREEN`).
    case screen

    /// The shield, which protects from all sides (`POWER_ARMOR_SHIELD`).
    case shield
}
