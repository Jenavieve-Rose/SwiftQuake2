// SPDX-License-Identifier: GPL-2.0-or-later
// gitem_t of id's game/g_local.h.
public import Quake2Networking

/// One kind of thing that players pick up and carry (`gitem_t`).
///
/// ```swift
/// Item(
///     className: "key_pass", name: "Security Pass", icon: "k_security", flags: [.staysInCooperative, .key],
///     pickUp: .key, drop: .general, pickUpSound: "items/pkup.wav",
///     worldModel: "models/items/keys/pass/tris.md2", worldEffects: .rotates, countWidth: 2)
/// ```
public struct Item: Sendable {
    /// The name by which maps place it, or `nil` if they can't (`classname`).
    public var className: String?

    /// The name that players read (`pickup_name`).
    public var name: String

    /// Its picture (`icon`).
    public var icon: String

    /// What sort of thing it is.
    public var flags: ItemFlags

    /// What happens when it is touched, or `nil` if it can't be picked up (`pickup`).
    public var pickUp: PickUpAction?

    /// What happens when the player uses it, or `nil` if that does nothing (`use`).
    public var use: ItemUse?

    /// What happens when the player drops it, or `nil` if that isn't possible (`drop`).
    public var drop: ItemDrop?

    /// The sound of picking it up (`pickup_sound`).
    public var pickUpSound: String?

    /// How it looks in the map (`world_model`).
    public var worldModel: String?

    /// How it moves and shines in the map (`world_model_flags`).
    public var worldEffects: EntityEffects

    /// How it looks in the player's hands (`view_model`).
    public var viewModel: String?

    /// How many digits the count beside the picture has (`count_width`).
    public var countWidth: Int

    /// For ammunition how much there is, for weapons how much a shot takes, for others the seconds until it is back.
    public var quantity: Int32

    /// The name of the ammunition that a weapon takes (`ammo`).
    public var ammunition: String?

    /// The number of the weapon that others see in the player's hands, or 0 (`weapmodel`).
    public var weaponModel: UInt8

    /// How it works in the player's hands, or `nil` if it can't be taken in hand (`weaponthink`).
    public var weapon: WeaponKind?

    /// How the armour protects, or `nil` for anything else (`info`).
    public var armor: ArmorKind?

    /// Which ammunition it is (`tag`).
    public var ammunitionKind: AmmunitionKind?

    /// Whether it is the small piece that adds to any armour (`ARMOR_SHARD`).
    public var isArmorShard: Bool

    /// What it needs besides: models, sounds and pictures (`precaches`).
    public var files: [String]

    /// Creates an item.
    ///
    /// - Parameters:
    ///   - className: The name by which maps place it.
    ///   - name: The name that players read.
    ///   - icon: Its picture.
    ///   - flags: What sort of thing it is.
    ///   - pickUp: What happens when it is touched.
    ///   - use: What happens when the player uses it.
    ///   - drop: What happens when the player drops it.
    ///   - pickUpSound: The sound of picking it up.
    ///   - worldModel: How it looks in the map.
    ///   - worldEffects: How it moves and shines in the map.
    ///   - viewModel: How it looks in the player's hands.
    ///   - countWidth: How many digits the count beside the picture has.
    ///   - quantity: How much there is, or how much a shot takes, or the seconds until it is back.
    ///   - ammunition: The name of the ammunition that a weapon takes.
    ///   - weaponModel: The number of the weapon that others see in the player's hands.
    ///   - weapon: How it works in the player's hands.
    ///   - armor: How the armour protects.
    ///   - ammunitionKind: Which ammunition it is.
    ///   - isArmorShard: Whether it is the small piece that adds to any armour.
    ///   - files: What it needs besides.
    public init(
        className: String? = nil, name: String, icon: String, flags: ItemFlags, pickUp: PickUpAction? = nil,
        use: ItemUse? = nil, drop: ItemDrop? = nil, pickUpSound: String? = nil, worldModel: String? = nil,
        worldEffects: EntityEffects = [], viewModel: String? = nil, countWidth: Int = 0, quantity: Int32 = 0,
        ammunition: String? = nil, weaponModel: UInt8 = 0, weapon: WeaponKind? = nil,
        armor: ArmorKind? = nil,
        ammunitionKind: AmmunitionKind? = nil, isArmorShard: Bool = false, files: [String] = []
    ) {
        self.className = className
        self.name = name
        self.icon = icon
        self.flags = flags
        self.pickUp = pickUp
        self.use = use
        self.drop = drop
        self.pickUpSound = pickUpSound
        self.worldModel = worldModel
        self.worldEffects = worldEffects
        self.viewModel = viewModel
        self.countWidth = countWidth
        self.quantity = quantity
        self.ammunition = ammunition
        self.weaponModel = weaponModel
        self.weapon = weapon
        self.armor = armor
        self.ammunitionKind = ammunitionKind
        self.isArmorShard = isArmorShard
        self.files = files
    }
}
