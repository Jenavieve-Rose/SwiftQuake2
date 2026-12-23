// SPDX-License-Identifier: GPL-2.0-or-later
// client_persistant_t, client_respawn_t and gclient_s of id's game/g_local.h.

/// What the game keeps of a player besides the entity (`gclient_s`).
///
/// This holds what the world needs: what a player carries, and what hits and items do to the player. Phase 8 adds
/// the view, the weapons and the scores.
///
/// ```swift
/// world[player: number]?.belongings.powerCubes |= 1
/// ```
public struct PlayerRecord: Sendable {
    /// What the player carries, which lasts from map to map.
    public var belongings = Belongings()

    /// How the player looks to others, as `model/skin`.
    public var skin = ""

    /// The player's frags, or the points of a co-operative game (`resp.score`).
    public var score: Int32 = 0

    /// The view angles of the player's last command (`cmd_angles`).
    public var commandAngles = SIMD3<Float>.zero

    /// The direction in which the player aims (`v_angle`).
    public var viewAngles = SIMD3<Float>.zero

    /// The velocity of the last frame, from which a fall is told (`oldvelocity`).
    public var oldVelocity = SIMD3<Float>.zero

    /// The weapon that the player is about to take up (`newweapon`).
    public var nextWeapon: ItemIndex?

    /// How brightly the screen flashes after a pick-up (`bonus_alpha`).
    public var pickUpFlash: Float = 0

    /// Until when the picked up item is shown (`pickup_msg_time`).
    public var pickUpMessageEnd: Float = 0

    /// The frame in which the quadruple damage ends (`quad_framenum`).
    public var quadEnd: Float = 0

    /// The frame in which the invulnerability ends (`invincible_framenum`).
    public var invulnerabilityEnd: Float = 0

    /// The frame in which the rebreather is used up (`breather_framenum`).
    public var breatherEnd: Float = 0

    /// The frame in which the environment suit is used up (`enviro_framenum`).
    public var environmentSuitEnd: Float = 0

    /// How many more shots are silent (`silencer_shots`).
    public var silencedShots: Int32 = 0

    /// What hits have done to the player in this frame.
    public var harm = FrameHarm()

    /// Creates the record of a player who has just come.
    public init() {}
}

/// What a player carries from map to map (`client_persistant_t`).
///
/// ```swift
/// world[player: number]?.belongings.limits.shells = 150
/// ```
public struct Belongings: Sendable {
    /// The player's name (`netname`).
    public var name = ""

    /// How many of each item the player has, by ``ItemIndex`` (`inventory`).
    public var inventory = [Int32](repeating: 0, count: 256)

    /// The item that the player has chosen in the list (`selected_item`).
    public var selectedItem: ItemIndex?

    /// The weapon in the player's hands.
    public var weapon: ItemIndex?

    /// How much ammunition the player can carry.
    public var limits = AmmunitionLimits()

    /// The power cubes that a player of a co-operative game has, a bit for each (`power_cubes`).
    public var powerCubes: Int32 = 0

    /// The most health that the player has as a rule (`max_health`).
    public var maximumHealth: Int32 = 0

    /// Creates the belongings of a player who has nothing.
    public init() {}

    /// Accesses how many of an item the player has.
    ///
    /// - Parameter item: The item.
    public subscript(item: ItemIndex) -> Int32 {
        get { inventory[Int(item.rawValue)] }
        set { inventory[Int(item.rawValue)] = newValue }
    }
}

/// How much of each kind of ammunition a player can carry (`max_bullets` and the others).
///
/// ```swift
/// limits.raise(to: AmmunitionLimits(bullets: 250, shells: 150, cells: 250, slugs: 75))
/// ```
public struct AmmunitionLimits: Sendable, Hashable {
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
public struct FrameHarm: Sendable, Hashable {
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
public struct ItemIndex: RawRepresentable, Sendable, Hashable {
    /// The place, where 0 is no item.
    public let rawValue: UInt8

    /// Creates an index.
    ///
    /// - Parameter rawValue: The place.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }
}
