// SPDX-License-Identifier: GPL-2.0-or-later
// The numbers of max_bullets and the others, damage_armor and the others, and ITEM_INDEX, of id's game/g_local.h.

/// How much of each kind of ammunition a player can carry (`max_bullets` and the others).
///
/// ```swift
/// limits.raise(to: AmmunitionLimits(bullets: 250, shells: 150, cells: 250, slugs: 75))
/// ```
public struct AmmunitionLimits: Sendable, Hashable, Codable {
    /// The most bullets.
    public var bullets: Int32

    /// The most shells.
    public var shells: Int32

    /// The most rockets.
    public var rockets: Int32

    /// The most grenades.
    public var grenades: Int32

    /// The most cells.
    public var cells: Int32

    /// The most slugs.
    public var slugs: Int32

    /// Creates limits.
    ///
    /// - Parameters:
    ///   - bullets: The most bullets.
    ///   - shells: The most shells.
    ///   - rockets: The most rockets.
    ///   - grenades: The most grenades.
    ///   - cells: The most cells.
    ///   - slugs: The most slugs.
    public init(
        bullets: Int32 = 0, shells: Int32 = 0, rockets: Int32 = 0, grenades: Int32 = 0, cells: Int32 = 0,
        slugs: Int32 = 0
    ) {
        self.bullets = bullets
        self.shells = shells
        self.rockets = rockets
        self.grenades = grenades
        self.cells = cells
        self.slugs = slugs
    }

    /// Raises each limit that is lower than another set's.
    ///
    /// - Parameter other: The other limits.
    public mutating func raise(to other: AmmunitionLimits) {
        bullets = max(bullets, other.bullets)
        shells = max(shells, other.shells)
        rockets = max(rockets, other.rockets)
        grenades = max(grenades, other.grenades)
        cells = max(cells, other.cells)
        slugs = max(slugs, other.slugs)
    }
}

/// What hits have done to a player in one frame, from which the view is shaken (`damage_armor` and the others).
///
/// ```swift
/// world[player: number]?.harm.blood += 10
/// ```
public struct FrameHarm: Sendable, Hashable, Codable {
    /// What the armour took (`damage_armor`).
    public var armor: Int32 = 0

    /// What the power armour took (`damage_parmor`).
    public var powerArmor: Int32 = 0

    /// What the health took (`damage_blood`).
    public var blood: Int32 = 0

    /// How hard the player was pushed (`damage_knockback`).
    public var knockback: Int32 = 0

    /// Where the last hit came from (`damage_from`).
    public var source = SIMD3<Float>.zero

    /// Creates a frame without hits.
    public init() {}
}

/// The place of an item in the game's catalogue (`ITEM_INDEX`).
///
/// ```swift
/// let shells = world.items.index(named: "Shells")
/// ```
public struct ItemIndex: RawRepresentable, Sendable, Hashable, Codable {
    /// The place, where 0 is no item.
    public let rawValue: UInt8

    /// Creates an index.
    ///
    /// - Parameter rawValue: The place.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }
}
