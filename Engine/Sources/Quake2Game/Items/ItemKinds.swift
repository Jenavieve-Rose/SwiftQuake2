// SPDX-License-Identifier: GPL-2.0-or-later
// IT_, gitem_armor_t and ammo_t of id's game/g_local.h, and the functions in itemlist of g_items.c.

/// What sort of thing an item is (`IT_`).
///
/// ```swift
/// if item.flags.contains(.staysInCooperative) { return }
/// ```
public struct ItemFlags: OptionSet, Sendable, Hashable {
    /// The flags as id's number.
    public let rawValue: Int32

    /// Creates flags from id's number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// The player can take it in hand (`IT_WEAPON`).
    public static let weapon = ItemFlags(rawValue: 1)

    /// Weapons use it up (`IT_AMMO`).
    public static let ammunition = ItemFlags(rawValue: 2)

    /// It protects (`IT_ARMOR`).
    public static let armor = ItemFlags(rawValue: 4)

    /// In a co-operative game it stays for the others (`IT_STAY_COOP`).
    public static let staysInCooperative = ItemFlags(rawValue: 8)

    /// It opens something (`IT_KEY`).
    public static let key = ItemFlags(rawValue: 0x10)

    /// It works for a while when it is used (`IT_POWERUP`).
    public static let powerUp = ItemFlags(rawValue: 0x20)
}

/// How a kind of armour protects (`gitem_armor_t`).
///
/// ```swift
/// let saved = ArmorKind.combat.normalProtection * damage
/// ```
public struct ArmorKind: Sendable, Hashable {
    /// How much there is of it when it is picked up (`base_count`).
    public let baseCount: Int32

    /// The most that a player can have of it (`max_count`).
    public let maximumCount: Int32

    /// The share of a hit that it takes (`normal_protection`).
    public let normalProtection: Float

    /// The share of a hit by an energy weapon that it takes (`energy_protection`).
    public let energyProtection: Float

    /// The jacket (`jacketarmor_info`).
    public static let jacket = ArmorKind(
        baseCount: 25, maximumCount: 50, normalProtection: 0.3, energyProtection: 0)

    /// The combat armour (`combatarmor_info`).
    public static let combat = ArmorKind(
        baseCount: 50, maximumCount: 100, normalProtection: 0.6, energyProtection: 0.3)

    /// The body armour (`bodyarmor_info`).
    public static let body = ArmorKind(
        baseCount: 100, maximumCount: 200, normalProtection: 0.8, energyProtection: 0.6)
}

/// The kinds of ammunition (`ammo_t`).
///
/// ```swift
/// let most = belongings.limits[.shells]
/// ```
public enum AmmunitionKind: Sendable, Hashable {
    /// For the machine gun and the chain gun (`AMMO_BULLETS`).
    case bullets

    /// For the shotguns (`AMMO_SHELLS`).
    case shells

    /// For the rocket launcher (`AMMO_ROCKETS`).
    case rockets

    /// For the hand and the grenade launcher (`AMMO_GRENADES`).
    case grenades

    /// For energy weapons and the power armour (`AMMO_CELLS`).
    case cells

    /// For the rail gun (`AMMO_SLUGS`).
    case slugs
}

extension AmmunitionLimits {
    /// Returns the most that a player can carry of a kind of ammunition.
    ///
    /// - Parameter kind: The kind.
    public subscript(kind: AmmunitionKind) -> Int32 {
        switch kind {
        case .bullets: bullets
        case .shells: shells
        case .rockets: rockets
        case .grenades: grenades
        case .cells: cells
        case .slugs: slugs
        }
    }
}

/// What happens when a player touches an item (`pickup`).
///
/// ```swift
/// let isTaken = try world.pickUp(entity, by: player, .key, in: &engine)
/// ```
public enum PickUpAction: Sendable, Hashable {
    /// The player puts on armour (`Pickup_Armor`).
    case armor

    /// The player takes a power armour (`Pickup_PowerArmor`).
    case powerArmor

    /// The player takes a weapon (`Pickup_Weapon`).
    case weapon

    /// The player takes ammunition (`Pickup_Ammo`).
    case ammunition

    /// The player takes a power-up (`Pickup_Powerup`).
    case powerUp

    /// The player can have more health for good (`Pickup_AncientHead`).
    case ancientHead

    /// The player is healed (`Pickup_Adrenaline`).
    case adrenaline

    /// The player can carry more ammunition (`Pickup_Bandolier`).
    case bandolier

    /// The player can carry much more ammunition (`Pickup_Pack`).
    case pack

    /// The player takes a key (`Pickup_Key`).
    case key

    /// The player gets health (`Pickup_Health`).
    case health

    /// An action that a mission pack brings.
    case added(AddedAction)
}

/// What happens when a player uses an item (`use`).
///
/// ```swift
/// try world.useItem(quad, by: player, in: &engine)
/// ```
public enum ItemUse: Sendable, Hashable {
    /// The player takes up a weapon (`Use_Weapon`).
    case weapon

    /// The player turns the power armour on or off (`Use_PowerArmor`).
    case powerArmor

    /// The player's hits are four times as hard (`Use_Quad`).
    case quad

    /// Nothing hurts the player (`Use_Invulnerability`).
    case invulnerability

    /// The player's shots are silent (`Use_Silencer`).
    case silencer

    /// The player can breathe under water (`Use_Breather`).
    case breather

    /// Slime and lava hurt the player less (`Use_Envirosuit`).
    case environmentSuit

    /// An action that a mission pack brings.
    case added(AddedAction)
}

/// What happens when a player drops an item (`drop`).
///
/// ```swift
/// try world.dropItem(key, by: player, in: &engine)
/// ```
public enum ItemDrop: Sendable, Hashable {
    /// The player drops one of it (`Drop_General`).
    case general

    /// The player drops ammunition (`Drop_Ammo`).
    case ammunition

    /// The player drops a weapon (`Drop_Weapon`).
    case weapon

    /// The player drops a power armour (`Drop_PowerArmor`).
    case powerArmor

    /// An action that a mission pack brings.
    case added(AddedAction)
}
