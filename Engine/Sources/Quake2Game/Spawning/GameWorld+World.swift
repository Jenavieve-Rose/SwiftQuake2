// SPDX-License-Identifier: GPL-2.0-or-later
// SP_worldspawn of id's game/g_spawn.c, SetItemNames of g_items.c and InitBodyQue of p_client.c.
import Quake2Commands
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Prepares the level itself: the sky, the music, the status bar and what every level needs (`SP_worldspawn`).
    ///
    /// - Parameters:
    ///   - number: The world.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    mutating func spawnWorld(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].movement = .push
        engine[number].solidity = .brushModel
        engine[number].isInUse = true
        engine[number].state.model = .world
        for _ in 0..<Self.bodyCount { self[try spawn(in: &engine)].className = "bodyque" }
        for index in items.indices { engine.setConfigString(.item(index.rawValue), to: items[index].name) }
        if let map = spawnKeys.nextMap {
            // id's code copied a name of any length into 64 bytes (bug B-7.5).
            if map.unicodeScalars.count < 64 {
                level.nextMap = map
            } else {
                engine.log("The name of the next map is too long.\n")
            }
        }
        if let title = self[number].keys.message, !title.isEmpty {
            engine.setConfigString(.mapName, to: title)
            level.title = String(title.prefix(63))
        } else {
            level.title = level.mapName
        }
        setSky(in: &engine)
        engine.setConfigString(.music, to: "\(self[number].soundSet)")
        let playerLimit = Int32(truncatingLikeX86: Double(engine.value(of: "maxclients")))
        engine.setConfigString(.playerLimit, to: "\(playerLimit)")
        engine.setConfigString(
            .statusBar, to: engine.isDeathmatch ? StatusBarLayout.deathmatch : StatusBarLayout.single)
        _ = engine.imageIndex(named: "i_help")
        level.healthPicture = engine.imageIndex(named: "i_health")
        _ = engine.imageIndex(named: "help")
        _ = engine.imageIndex(named: "field_3")
        engine.variables.set("sv_gravity", to: spawnKeys.gravity ?? "800")
        loadCommonFiles(in: &engine)
        for (style, text) in Self.lightStyles { engine.setConfigString(.lightStyle(style), to: text) }
    }

    /// Tells the players' machines which sky the map has.
    ///
    /// - Parameter engine: What the game can ask of the server.
    private func setSky(in engine: inout some GameEngine) {
        let sky = spawnKeys.sky ?? ""
        engine.setConfigString(.sky, to: sky.isEmpty ? "unit1_" : sky)
        engine.setConfigString(.skyRotation, to: spawnKeys.skyRotation.fixedPointText)
        let axis = spawnKeys.skyAxis
        let numbers = [axis.x, axis.y, axis.z].map(\.fixedPointText)
        engine.setConfigString(.skyAxis, to: numbers.joined(separator: " "))
    }

    /// Has the server load what every level needs, in id's order, which gives each file its number.
    ///
    /// - Parameter engine: What the game can ask of the server.
    private mutating func loadCommonFiles(in engine: inout some GameEngine) {
        _ = engine.soundIndex(named: "player/fry.wav")
        loadFiles(of: items.index(named: "Blaster"), in: &engine)
        for name in Self.firstSounds { _ = engine.soundIndex(named: name) }
        for name in Self.weaponModels { _ = engine.modelIndex(named: name) }
        for name in Self.lastSounds { _ = engine.soundIndex(named: name) }
        smallMeatModel = engine.modelIndex(named: "models/objects/gibs/sm_meat/tris.md2")
        for part in ["arm", "bone", "bone2", "chest", "skull", "head2"] {
            _ = engine.modelIndex(named: "models/objects/gibs/\(part)/tris.md2")
        }
    }

    // MARK: What every level needs

    /// Sounds of the game and of the players.
    ///
    /// Those with a `*` differ by the player's model.
    private static let firstSounds = [
        "player/lava1.wav", "player/lava2.wav", "misc/pc_up.wav", "misc/talk1.wav", "misc/udeath.wav",
        "items/respawn1.wav", "*death1.wav", "*death2.wav", "*death3.wav", "*death4.wav", "*fall1.wav", "*fall2.wav",
        "*gurp1.wav", "*gurp2.wav", "*jump1.wav", "*pain25_1.wav", "*pain25_2.wav", "*pain50_1.wav", "*pain50_2.wav",
        "*pain75_1.wav", "*pain75_2.wav", "*pain100_1.wav", "*pain100_2.wav",
    ]

    /// The weapons that others see in a player's hands, in the order of ``Item/weaponModel``.
    private static let weaponModels = [
        "#w_blaster.md2", "#w_shotgun.md2", "#w_sshotgun.md2", "#w_machinegun.md2", "#w_chaingun.md2",
        "#a_grenades.md2", "#w_glauncher.md2", "#w_rlauncher.md2", "#w_hyperblaster.md2", "#w_railgun.md2",
        "#w_bfg.md2",
    ]

    /// Sounds of water, items and flies.
    private static let lastSounds = [
        "player/gasp1.wav", "player/gasp2.wav", "player/watr_in.wav", "player/watr_out.wav", "player/watr_un.wav",
        "player/u_breath1.wav", "player/u_breath2.wav", "items/pkup.wav", "world/land.wav", "misc/h2ohit1.wav",
        "items/damage.wav", "items/protect.wav", "items/protect4.wav", "weapons/noammo.wav",
        "infantry/inflies1.wav",
    ]

    /// How the lights of each style change, a letter for each tenth of a second: `a` is dark, `z` is twice as bright.
    private static let lightStyles: [(UInt8, String)] = [
        (0, "m"),
        (1, "mmnmmommommnonmmonqnmmo"),
        (2, "abcdefghijklmnopqrstuvwxyzyxwvutsrqponmlkjihgfedcba"),
        (3, "mmmmmaaaaammmmmaaaaaabcdefgabcdefg"),
        (4, "mamamamamama"),
        (5, "jklmnopqrstuvwxyzyxwvutsrqponmlkj"),
        (6, "nmonqnmomnmomomno"),
        (7, "mmmaaaabcdefgmmmmaaaammmaamm"),
        (8, "mmmaaammmaaammmabcdefaaaammmmabcdefmmmaaaa"),
        (9, "aaaaaaaazzzzzzzz"),
        (10, "mmamammmmammamamaaamammma"),
        (11, "abcdefghijklmnopqrrqponmlkjihgfedcba"),
        (63, "a"),
    ]
}
