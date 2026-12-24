// SPDX-License-Identifier: GPL-2.0-or-later
// FL_, MOVETYPE_, DAMAGE_ and DEAD_ of id's game/g_local.h.

/// What an entity can do and what can't be done to it (`flags`).
///
/// ```swift
/// world[gib].flags.insert(.ignoresKnockback)
/// ```
public struct EntityFlags: OptionSet, Sendable, Hashable, Codable {
    /// The flags as id's number.
    public let rawValue: UInt32

    /// Creates flags from id's number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    /// It flies (`FL_FLY`).
    public static let flies = EntityFlags(rawValue: 1)

    /// It swims, and so can't drown (`FL_SWIM`).
    public static let swims = EntityFlags(rawValue: 2)

    /// Lasers don't hurt it (`FL_IMMUNE_LASER`).
    public static let ignoresLasers = EntityFlags(rawValue: 4)

    /// It is in a liquid (`FL_INWATER`).
    public static let isInLiquid = EntityFlags(rawValue: 8)

    /// Nothing hurts it (`FL_GODMODE`).
    public static let godMode = EntityFlags(rawValue: 0x10)

    /// Monsters don't notice it (`FL_NOTARGET`).
    public static let noTarget = EntityFlags(rawValue: 0x20)

    /// Slime doesn't hurt it (`FL_IMMUNE_SLIME`).
    public static let ignoresSlime = EntityFlags(rawValue: 0x40)

    /// Lava doesn't hurt it (`FL_IMMUNE_LAVA`).
    public static let ignoresLava = EntityFlags(rawValue: 0x80)

    /// It doesn't stand on the ground with all corners (`FL_PARTIALGROUND`).
    public static let isPartlyOnGround = EntityFlags(rawValue: 0x100)

    /// It is jumping out of the water (`FL_WATERJUMP`).
    public static let isJumpingFromWater = EntityFlags(rawValue: 0x200)

    /// It is part of a team, but not the first (`FL_TEAMSLAVE`).
    public static let followsTeam = EntityFlags(rawValue: 0x400)

    /// Hits don't push it (`FL_NO_KNOCKBACK`).
    public static let ignoresKnockback = EntityFlags(rawValue: 0x800)

    /// Its power armour is on (`FL_POWER_ARMOR`).
    public static let powerArmor = EntityFlags(rawValue: 0x1000)

    /// It is an item that comes back (`FL_RESPAWN`).
    public static let respawns = EntityFlags(rawValue: 0x8000_0000)
}

/// How an entity moves (`movetype_t`).
///
/// ```swift
/// world[gib].movement = .toss
/// ```
public enum MovementKind: Int32, Sendable, Codable {
    /// It never moves (`MOVETYPE_NONE`).
    case none

    /// It moves through everything (`MOVETYPE_NOCLIP`).
    case noClip

    /// It pushes what is in its way (`MOVETYPE_PUSH`).
    case push

    /// It pushes, but is meant to stop at what is in its way (`MOVETYPE_STOP`).
    case stop

    /// It walks, as players do (`MOVETYPE_WALK`).
    case walk

    /// It walks, falls and stands at edges, as monsters do (`MOVETYPE_STEP`).
    case step

    /// It flies straight (`MOVETYPE_FLY`).
    case fly

    /// It falls and stays where it lands (`MOVETYPE_TOSS`).
    case toss

    /// It flies straight, and is larger to monsters (`MOVETYPE_FLYMISSILE`).
    case flyMissile

    /// It falls and bounces (`MOVETYPE_BOUNCE`).
    case bounce
}

/// Whether hits hurt an entity (`damage_t`).
///
/// ```swift
/// guard world[target].vulnerability != .none else { return }
/// ```
public enum Vulnerability: Int32, Sendable, Codable {
    /// They don't (`DAMAGE_NO`).
    case none

    /// They do (`DAMAGE_YES`).
    case hurt

    /// They do, and the player's aim is helped (`DAMAGE_AIM`).
    case aimedAt
}

/// Whether an entity is alive (`deadflag`).
///
/// ```swift
/// world[body].life = .dead
/// ```
public enum LifeState: Int32, Sendable, Codable {
    /// It is alive (`DEAD_NO`).
    case alive

    /// It is falling over (`DEAD_DYING`).
    case dying

    /// It is dead (`DEAD_DEAD`).
    case dead

    /// It is dead, and may come back (`DEAD_RESPAWNABLE`).
    case respawnable
}
