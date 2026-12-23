// SPDX-License-Identifier: GPL-2.0-or-later
// MOD_ and DAMAGE_ of id's game/g_local.h.

/// What hurt someone, from which the message about a death is made (`MOD_`).
///
/// ```swift
/// try world.hurt(target, by: .crush, amount: 10, in: &engine)
/// ```
public struct CauseOfDeath: RawRepresentable, Sendable, Hashable {
    /// id's number for it.
    public var rawValue: Int32

    /// Creates a cause from id's number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// Whether a player of the same team did it (`MOD_FRIENDLY_FIRE`).
    public var isFriendlyFire: Bool {
        get { rawValue & Self.friendlyFire != 0 }
        set { rawValue = newValue ? rawValue | Self.friendlyFire : rawValue & ~Self.friendlyFire }
    }

    /// The bit for ``isFriendlyFire``.
    private static let friendlyFire: Int32 = 0x800_0000

    /// Nothing that is known (`MOD_UNKNOWN`).
    public static let unknown = CauseOfDeath(rawValue: 0)

    /// The blaster (`MOD_BLASTER`).
    public static let blaster = CauseOfDeath(rawValue: 1)

    /// A bolt of the hyperblaster (`MOD_HYPERBLASTER`).
    public static let hyperblaster = CauseOfDeath(rawValue: 10)

    /// Water (`MOD_WATER`).
    public static let water = CauseOfDeath(rawValue: 17)

    /// Slime (`MOD_SLIME`).
    public static let slime = CauseOfDeath(rawValue: 18)

    /// Lava (`MOD_LAVA`).
    public static let lava = CauseOfDeath(rawValue: 19)

    /// Something heavy that moves (`MOD_CRUSH`).
    public static let crush = CauseOfDeath(rawValue: 20)

    /// Someone who appeared in the same place (`MOD_TELEFRAG`).
    public static let telefrag = CauseOfDeath(rawValue: 21)

    /// Something that broke apart (`MOD_EXPLOSIVE`).
    public static let explosive = CauseOfDeath(rawValue: 25)

    /// An exploding box (`MOD_BARREL`).
    public static let barrel = CauseOfDeath(rawValue: 26)

    /// A bomb (`MOD_BOMB`).
    public static let bomb = CauseOfDeath(rawValue: 27)

    /// An exit that may not be used (`MOD_EXIT`).
    public static let exit = CauseOfDeath(rawValue: 28)

    /// A splash of sparks or lava (`MOD_SPLASH`).
    public static let splash = CauseOfDeath(rawValue: 29)

    /// A laser of the map (`MOD_TARGET_LASER`).
    public static let laser = CauseOfDeath(rawValue: 30)

    /// A dangerous place (`MOD_TRIGGER_HURT`).
    public static let trigger = CauseOfDeath(rawValue: 31)

    /// A blaster of the map (`MOD_TARGET_BLASTER`).
    public static let mapBlaster = CauseOfDeath(rawValue: 33)
}

/// How a hit works (`DAMAGE_`).
///
/// ```swift
/// let options: HitOptions = [.isIndirect, .ignoresArmor]
/// ```
public struct HitOptions: OptionSet, Sendable, Hashable {
    /// The options as id's number.
    public let rawValue: Int32

    /// Creates options from id's number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// It comes from an explosion nearby (`DAMAGE_RADIUS`).
    public static let isIndirect = HitOptions(rawValue: 1)

    /// Armour doesn't help (`DAMAGE_NO_ARMOR`).
    public static let ignoresArmor = HitOptions(rawValue: 2)

    /// It comes from a weapon that shoots energy (`DAMAGE_ENERGY`).
    public static let isEnergy = HitOptions(rawValue: 4)

    /// It pushes nothing (`DAMAGE_NO_KNOCKBACK`).
    public static let hasNoKnockback = HitOptions(rawValue: 8)

    /// It is a bullet, which makes other sparks (`DAMAGE_BULLET`).
    public static let isBullet = HitOptions(rawValue: 0x10)

    /// Nothing helps against it (`DAMAGE_NO_PROTECTION`).
    public static let ignoresProtection = HitOptions(rawValue: 0x20)
}
