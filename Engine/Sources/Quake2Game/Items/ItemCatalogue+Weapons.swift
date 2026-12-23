// SPDX-License-Identifier: GPL-2.0-or-later
// The weapons of itemlist in id's game/g_items.c.

import Quake2Networking

extension ItemCatalogue {
    /// The weapons, and the grenades, which are thrown.
    static let weapons: [Item] = [
        Item(
            className: "weapon_blaster", name: "Blaster", icon: "w_blaster", flags: [.weapon, .staysInCooperative],
            use: .weapon, pickUpSound: "misc/w_pkup.wav", viewModel: "models/weapons/v_blast/tris.md2",
            weaponModel: 1, weapon: .blaster, files: ["weapons/blastf1a.wav", "misc/lasfly.wav"]),
        Item(
            className: "weapon_shotgun", name: "Shotgun", icon: "w_shotgun", flags: [.weapon, .staysInCooperative],
            pickUp: .weapon, use: .weapon, drop: .weapon, pickUpSound: "misc/w_pkup.wav",
            worldModel: "models/weapons/g_shotg/tris.md2", worldEffects: .rotates,
            viewModel: "models/weapons/v_shotg/tris.md2", quantity: 1, ammunition: "Shells",
            weaponModel: 2, weapon: .shotgun,
            files: ["weapons/shotgf1b.wav", "weapons/shotgr1b.wav"]),
        Item(
            className: "weapon_supershotgun", name: "Super Shotgun", icon: "w_sshotgun",
            flags: [.weapon, .staysInCooperative], pickUp: .weapon, use: .weapon, drop: .weapon,
            pickUpSound: "misc/w_pkup.wav", worldModel: "models/weapons/g_shotg2/tris.md2", worldEffects: .rotates,
            viewModel: "models/weapons/v_shotg2/tris.md2", quantity: 2, ammunition: "Shells",
            weaponModel: 3, weapon: .superShotgun,
            files: ["weapons/sshotf1b.wav"]),
        Item(
            className: "weapon_machinegun", name: "Machinegun", icon: "w_machinegun",
            flags: [.weapon, .staysInCooperative], pickUp: .weapon, use: .weapon, drop: .weapon,
            pickUpSound: "misc/w_pkup.wav", worldModel: "models/weapons/g_machn/tris.md2", worldEffects: .rotates,
            viewModel: "models/weapons/v_machn/tris.md2", quantity: 1, ammunition: "Bullets",
            weaponModel: 4, weapon: .machineGun,
            files: [
                "weapons/machgf1b.wav", "weapons/machgf2b.wav", "weapons/machgf3b.wav", "weapons/machgf4b.wav",
                "weapons/machgf5b.wav",
            ]),
        Item(
            className: "weapon_chaingun", name: "Chaingun", icon: "w_chaingun", flags: [.weapon, .staysInCooperative],
            pickUp: .weapon, use: .weapon, drop: .weapon, pickUpSound: "misc/w_pkup.wav",
            worldModel: "models/weapons/g_chain/tris.md2", worldEffects: .rotates,
            viewModel: "models/weapons/v_chain/tris.md2", quantity: 1, ammunition: "Bullets",
            weaponModel: 5, weapon: .chaingun,
            files: [
                "weapons/chngnu1a.wav", "weapons/chngnl1a.wav", "weapons/machgf3b.wav`", "weapons/chngnd1a.wav",
            ]),
        Item(
            className: "ammo_grenades", name: "Grenades", icon: "a_grenades", flags: [.ammunition, .weapon],
            pickUp: .ammunition, use: .weapon, drop: .ammunition, pickUpSound: "misc/am_pkup.wav",
            worldModel: "models/items/ammo/grenades/medium/tris.md2", viewModel: "models/weapons/v_handgr/tris.md2",
            countWidth: 3, quantity: 5, ammunition: "grenades",
            weaponModel: 6, weapon: .handGrenade, ammunitionKind: .grenades,
            files: [
                "weapons/hgrent1a.wav", "weapons/hgrena1b.wav", "weapons/hgrenc1b.wav", "weapons/hgrenb1a.wav",
                "weapons/hgrenb2a.wav",
            ]),
        Item(
            className: "weapon_grenadelauncher", name: "Grenade Launcher", icon: "w_glauncher",
            flags: [.weapon, .staysInCooperative], pickUp: .weapon, use: .weapon, drop: .weapon,
            pickUpSound: "misc/w_pkup.wav", worldModel: "models/weapons/g_launch/tris.md2", worldEffects: .rotates,
            viewModel: "models/weapons/v_launch/tris.md2", quantity: 1, ammunition: "Grenades",
            weaponModel: 7, weapon: .grenadeLauncher,
            files: [
                "models/objects/grenade/tris.md2", "weapons/grenlf1a.wav", "weapons/grenlr1b.wav",
                "weapons/grenlb1b.wav",
            ]),
        Item(
            className: "weapon_rocketlauncher", name: "Rocket Launcher", icon: "w_rlauncher",
            flags: [.weapon, .staysInCooperative], pickUp: .weapon, use: .weapon, drop: .weapon,
            pickUpSound: "misc/w_pkup.wav", worldModel: "models/weapons/g_rocket/tris.md2", worldEffects: .rotates,
            viewModel: "models/weapons/v_rocket/tris.md2", quantity: 1, ammunition: "Rockets",
            weaponModel: 8, weapon: .rocketLauncher,
            files: [
                "models/objects/rocket/tris.md2", "weapons/rockfly.wav", "weapons/rocklf1a.wav",
                "weapons/rocklr1b.wav", "models/objects/debris2/tris.md2",
            ]),
        Item(
            className: "weapon_hyperblaster", name: "HyperBlaster", icon: "w_hyperblaster",
            flags: [.weapon, .staysInCooperative], pickUp: .weapon, use: .weapon, drop: .weapon,
            pickUpSound: "misc/w_pkup.wav", worldModel: "models/weapons/g_hyperb/tris.md2", worldEffects: .rotates,
            viewModel: "models/weapons/v_hyperb/tris.md2", quantity: 1, ammunition: "Cells",
            weaponModel: 9, weapon: .hyperblaster,
            files: [
                "weapons/hyprbu1a.wav", "weapons/hyprbl1a.wav", "weapons/hyprbf1a.wav", "weapons/hyprbd1a.wav",
                "misc/lasfly.wav",
            ]),
        Item(
            className: "weapon_railgun", name: "Railgun", icon: "w_railgun", flags: [.weapon, .staysInCooperative],
            pickUp: .weapon, use: .weapon, drop: .weapon, pickUpSound: "misc/w_pkup.wav",
            worldModel: "models/weapons/g_rail/tris.md2", worldEffects: .rotates,
            viewModel: "models/weapons/v_rail/tris.md2", quantity: 1, ammunition: "Slugs",
            weaponModel: 10, weapon: .railgun,
            files: ["weapons/rg_hum.wav"]),
        Item(
            className: "weapon_bfg", name: "BFG10K", icon: "w_bfg", flags: [.weapon, .staysInCooperative],
            pickUp: .weapon, use: .weapon, drop: .weapon, pickUpSound: "misc/w_pkup.wav",
            worldModel: "models/weapons/g_bfg/tris.md2", worldEffects: .rotates,
            viewModel: "models/weapons/v_bfg/tris.md2", quantity: 50, ammunition: "Cells",
            weaponModel: 11, weapon: .bfg,
            files: [
                "sprites/s_bfg1.sp2", "sprites/s_bfg2.sp2", "sprites/s_bfg3.sp2", "weapons/bfg__f1y.wav",
                "weapons/bfg__l1a.wav", "weapons/bfg__x1b.wav", "weapons/bfg_hum.wav",
            ]),
    ]
}
