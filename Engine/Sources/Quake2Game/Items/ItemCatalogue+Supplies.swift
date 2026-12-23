// SPDX-License-Identifier: GPL-2.0-or-later
// The armour, ammunition and power-ups of itemlist in id's game/g_items.c.

import Quake2Networking

extension ItemCatalogue {
    /// The armour and the power armour.
    static let armor: [Item] = [
        Item(
            className: "item_armor_body", name: "Body Armor", icon: "i_bodyarmor", flags: .armor, pickUp: .armor,
            pickUpSound: "misc/ar1_pkup.wav", worldModel: "models/items/armor/body/tris.md2", worldEffects: .rotates,
            countWidth: 3, armor: .body),
        Item(
            className: "item_armor_combat", name: "Combat Armor", icon: "i_combatarmor", flags: .armor,
            pickUp: .armor, pickUpSound: "misc/ar1_pkup.wav", worldModel: "models/items/armor/combat/tris.md2",
            worldEffects: .rotates, countWidth: 3, armor: .combat),
        Item(
            className: "item_armor_jacket", name: "Jacket Armor", icon: "i_jacketarmor", flags: .armor,
            pickUp: .armor, pickUpSound: "misc/ar1_pkup.wav", worldModel: "models/items/armor/jacket/tris.md2",
            worldEffects: .rotates, countWidth: 3, armor: .jacket),
        Item(
            className: "item_armor_shard", name: "Armor Shard", icon: "i_jacketarmor", flags: .armor, pickUp: .armor,
            pickUpSound: "misc/ar2_pkup.wav", worldModel: "models/items/armor/shard/tris.md2", worldEffects: .rotates,
            countWidth: 3, isArmorShard: true),
        Item(
            className: "item_power_screen", name: "Power Screen", icon: "i_powerscreen", flags: .armor,
            pickUp: .powerArmor, use: .powerArmor, drop: .powerArmor, pickUpSound: "misc/ar3_pkup.wav",
            worldModel: "models/items/armor/screen/tris.md2", worldEffects: .rotates, quantity: 60),
        Item(
            className: "item_power_shield", name: "Power Shield", icon: "i_powershield", flags: .armor,
            pickUp: .powerArmor, use: .powerArmor, drop: .powerArmor, pickUpSound: "misc/ar3_pkup.wav",
            worldModel: "models/items/armor/shield/tris.md2", worldEffects: .rotates, quantity: 60,
            files: ["misc/power2.wav", "misc/power1.wav"]),
    ]

    /// The ammunition, except the grenades.
    static let ammunition: [Item] = [
        Item(
            className: "ammo_shells", name: "Shells", icon: "a_shells", flags: .ammunition, pickUp: .ammunition,
            drop: .ammunition, pickUpSound: "misc/am_pkup.wav",
            worldModel: "models/items/ammo/shells/medium/tris.md2", countWidth: 3, quantity: 10,
            ammunitionKind: .shells),
        Item(
            className: "ammo_bullets", name: "Bullets", icon: "a_bullets", flags: .ammunition, pickUp: .ammunition,
            drop: .ammunition, pickUpSound: "misc/am_pkup.wav",
            worldModel: "models/items/ammo/bullets/medium/tris.md2", countWidth: 3, quantity: 50,
            ammunitionKind: .bullets),
        Item(
            className: "ammo_cells", name: "Cells", icon: "a_cells", flags: .ammunition, pickUp: .ammunition,
            drop: .ammunition, pickUpSound: "misc/am_pkup.wav", worldModel: "models/items/ammo/cells/medium/tris.md2",
            countWidth: 3, quantity: 50, ammunitionKind: .cells),
        Item(
            className: "ammo_rockets", name: "Rockets", icon: "a_rockets", flags: .ammunition, pickUp: .ammunition,
            drop: .ammunition, pickUpSound: "misc/am_pkup.wav",
            worldModel: "models/items/ammo/rockets/medium/tris.md2", countWidth: 3, quantity: 5,
            ammunitionKind: .rockets),
        Item(
            className: "ammo_slugs", name: "Slugs", icon: "a_slugs", flags: .ammunition, pickUp: .ammunition,
            drop: .ammunition, pickUpSound: "misc/am_pkup.wav", worldModel: "models/items/ammo/slugs/medium/tris.md2",
            countWidth: 3, quantity: 10, ammunitionKind: .slugs),
    ]

    /// The power-ups and what makes a player stronger for good.
    static let powerUps: [Item] = [
        Item(
            className: "item_quad", name: "Quad Damage", icon: "p_quad", flags: .powerUp, pickUp: .powerUp,
            use: .quad, drop: .general, pickUpSound: "items/pkup.wav", worldModel: "models/items/quaddama/tris.md2",
            worldEffects: .rotates, countWidth: 2, quantity: 60,
            files: ["items/damage.wav", "items/damage2.wav", "items/damage3.wav"]),
        Item(
            className: "item_invulnerability", name: "Invulnerability", icon: "p_invulnerability", flags: .powerUp,
            pickUp: .powerUp, use: .invulnerability, drop: .general, pickUpSound: "items/pkup.wav",
            worldModel: "models/items/invulner/tris.md2", worldEffects: .rotates, countWidth: 2, quantity: 300,
            files: ["items/protect.wav", "items/protect2.wav", "items/protect4.wav"]),
        Item(
            className: "item_silencer", name: "Silencer", icon: "p_silencer", flags: .powerUp, pickUp: .powerUp,
            use: .silencer, drop: .general, pickUpSound: "items/pkup.wav",
            worldModel: "models/items/silencer/tris.md2", worldEffects: .rotates, countWidth: 2, quantity: 60),
        Item(
            className: "item_breather", name: "Rebreather", icon: "p_rebreather",
            flags: [.staysInCooperative, .powerUp], pickUp: .powerUp, use: .breather, drop: .general,
            pickUpSound: "items/pkup.wav", worldModel: "models/items/breather/tris.md2", worldEffects: .rotates,
            countWidth: 2, quantity: 60, files: ["items/airout.wav"]),
        Item(
            className: "item_enviro", name: "Environment Suit", icon: "p_envirosuit",
            flags: [.staysInCooperative, .powerUp], pickUp: .powerUp, use: .environmentSuit, drop: .general,
            pickUpSound: "items/pkup.wav", worldModel: "models/items/enviro/tris.md2", worldEffects: .rotates,
            countWidth: 2, quantity: 60, files: ["items/airout.wav"]),
        Item(
            className: "item_ancient_head", name: "Ancient Head", icon: "i_fixme", flags: [], pickUp: .ancientHead,
            pickUpSound: "items/pkup.wav", worldModel: "models/items/c_head/tris.md2", worldEffects: .rotates,
            countWidth: 2, quantity: 60),
        Item(
            className: "item_adrenaline", name: "Adrenaline", icon: "p_adrenaline", flags: [], pickUp: .adrenaline,
            pickUpSound: "items/pkup.wav", worldModel: "models/items/adrenal/tris.md2", worldEffects: .rotates,
            countWidth: 2, quantity: 60),
        Item(
            className: "item_bandolier", name: "Bandolier", icon: "p_bandolier", flags: [], pickUp: .bandolier,
            pickUpSound: "items/pkup.wav", worldModel: "models/items/band/tris.md2", worldEffects: .rotates,
            countWidth: 2, quantity: 60),
        Item(
            className: "item_pack", name: "Ammo Pack", icon: "i_pack", flags: [], pickUp: .pack,
            pickUpSound: "items/pkup.wav", worldModel: "models/items/pack/tris.md2", worldEffects: .rotates,
            countWidth: 2, quantity: 180),
    ]
}
