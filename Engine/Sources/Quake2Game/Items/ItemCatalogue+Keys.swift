// SPDX-License-Identifier: GPL-2.0-or-later
// The keys and the health of itemlist in id's game/g_items.c.

import Quake2Networking

extension ItemCatalogue {
    /// The keys, which stay for the other players of a co-operative game.
    static let keys: [Item] = [
        Item(
            className: "key_data_cd", name: "Data CD", icon: "k_datacd", flags: [.staysInCooperative, .key],
            pickUp: .key, drop: .general, pickUpSound: "items/pkup.wav",
            worldModel: "models/items/keys/data_cd/tris.md2", worldEffects: .rotates, countWidth: 2),
        Item(
            className: "key_power_cube", name: "Power Cube", icon: "k_powercube", flags: [.staysInCooperative, .key],
            pickUp: .key, drop: .general, pickUpSound: "items/pkup.wav",
            worldModel: "models/items/keys/power/tris.md2", worldEffects: .rotates, countWidth: 2),
        Item(
            className: "key_pyramid", name: "Pyramid Key", icon: "k_pyramid", flags: [.staysInCooperative, .key],
            pickUp: .key, drop: .general, pickUpSound: "items/pkup.wav",
            worldModel: "models/items/keys/pyramid/tris.md2", worldEffects: .rotates, countWidth: 2),
        Item(
            className: "key_data_spinner", name: "Data Spinner", icon: "k_dataspin",
            flags: [.staysInCooperative, .key], pickUp: .key, drop: .general, pickUpSound: "items/pkup.wav",
            worldModel: "models/items/keys/spinner/tris.md2", worldEffects: .rotates, countWidth: 2),
        Item(
            className: "key_pass", name: "Security Pass", icon: "k_security", flags: [.staysInCooperative, .key],
            pickUp: .key, drop: .general, pickUpSound: "items/pkup.wav",
            worldModel: "models/items/keys/pass/tris.md2", worldEffects: .rotates, countWidth: 2),
        Item(
            className: "key_blue_key", name: "Blue Key", icon: "k_bluekey", flags: [.staysInCooperative, .key],
            pickUp: .key, drop: .general, pickUpSound: "items/pkup.wav", worldModel: "models/items/keys/key/tris.md2",
            worldEffects: .rotates, countWidth: 2),
        Item(
            className: "key_red_key", name: "Red Key", icon: "k_redkey", flags: [.staysInCooperative, .key],
            pickUp: .key, drop: .general, pickUpSound: "items/pkup.wav",
            worldModel: "models/items/keys/red_key/tris.md2", worldEffects: .rotates, countWidth: 2),
        Item(
            className: "key_commander_head", name: "Commander's Head", icon: "k_comhead",
            flags: [.staysInCooperative, .key], pickUp: .key, drop: .general, pickUpSound: "items/pkup.wav",
            worldModel: "models/monsters/commandr/head/tris.md2", worldEffects: .gib, countWidth: 2),
        Item(
            className: "key_airstrike_target", name: "Airstrike Marker", icon: "i_airstrike",
            flags: [.staysInCooperative, .key], pickUp: .key, drop: .general, pickUpSound: "items/pkup.wav",
            worldModel: "models/items/keys/target/tris.md2", worldEffects: .rotates, countWidth: 2),
    ]

    /// The health, whose amount the entity knows.
    static let health: [Item] = [
        Item(
            name: "Health", icon: "i_health", flags: [], pickUp: .health, pickUpSound: "items/pkup.wav",
            countWidth: 3,
            files: ["items/s_health.wav", "items/n_health.wav", "items/l_health.wav", "items/m_health.wav"])
    ]
}
