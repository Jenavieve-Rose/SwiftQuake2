// SPDX-License-Identifier: GPL-2.0-or-later
// Pickup_Weapon, ChangeWeapon, NoAmmoWeaponChange, Think_Weapon, Use_Weapon and Drop_Weapon of id's game/p_weapon.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The number of the model that stands for the player's own (`modelindex` 255).
    static let playerModel = ModelIndex(rawValue: 255)

    /// The weapons that a player without ammunition tries, the best first, with what each must have.
    private static let fallbackWeapons: [(weapon: String, ammunition: String, minimum: Int32)] = [
        ("Railgun", "Slugs", 1), ("HyperBlaster", "Cells", 1), ("Chaingun", "Bullets", 1),
        ("Machinegun", "Bullets", 1), ("Super Shotgun", "Shells", 2), ("Shotgun", "Shells", 1),
    ]

    // MARK: Having weapons

    /// Lets a player take a weapon (`Pickup_Weapon`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - index: Which weapon.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if the weapon stays for others.
    mutating func pickUpWeapon(
        _ number: EntityNumber, _ index: ItemIndex, by player: EntityNumber, in engine: inout some GameEngine
    ) -> Bool {
        guard let before = self[player: player]?.belongings else { return false }
        let flags = self[number].spawnFlags
        let isDropped = flags & ItemSpawnFlags.dropped != 0
        let isFromDead = flags & ItemSpawnFlags.droppedByDead != 0
        let staysForOthers = engine.isCooperative || engine.deathmatchRules.contains(.weaponsStay)
        if staysForOthers, before[index] != 0, !isDropped, !isFromDead { return false }
        self[player: player]?.belongings[index] += 1
        if !isDropped {
            if let name = items[index].ammunition, let ammunition = items.index(named: name) {
                let isEndless = engine.deathmatchRules.contains(.infiniteAmmunition)
                _ = addAmmunition(isEndless ? 1000 : items[ammunition].quantity, of: ammunition, to: player)
            }
            if !isFromDead {
                if engine.isDeathmatch {
                    if staysForOthers {
                        self[number].flags.insert(.respawns)
                    } else {
                        hideItem(number, for: 30, in: &engine)
                    }
                }
                if engine.isCooperative { self[number].flags.insert(.respawns) }
            }
        }
        let isNew = before.weapon != index && before[index] == 0
        if isNew, !engine.isDeathmatch || before.weapon == items.index(named: "Blaster") {
            self[player: player]?.weaponry.nextWeapon = index
        }
        return true
    }

    /// Lets a player take up a weapon as soon as the old one is put away (`Use_Weapon`).
    ///
    /// - Parameters:
    ///   - index: The weapon.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func useWeapon(
        _ index: ItemIndex, by player: EntityNumber, in engine: inout some GameEngine
    ) {
        guard let belongings = self[player: player]?.belongings, belongings.weapon != index else { return }
        let item = items[index]
        if let name = item.ammunition, engine.value(of: "g_select_empty") == 0, !item.flags.contains(.ammunition),
            let ammunition = items.index(named: name)
        {
            let count = belongings[ammunition]
            guard count >= item.quantity, count != 0 else {
                let lack = count == 0 ? "No" : "Not enough"
                engine.print(
                    "\(lack) \(items[ammunition].name) for \(item.name).\n", to: player, level: .high)
                return
            }
        }
        self[player: player]?.weaponry.nextWeapon = index
    }

    /// Lets a player drop a weapon, but not the only one of its kind that is in use (`Drop_Weapon`).
    ///
    /// - Parameters:
    ///   - index: The weapon.
    ///   - player: The player, who has it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    mutating func dropWeapon(
        _ index: ItemIndex, by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard !engine.deathmatchRules.contains(.weaponsStay), let record = self[player: player] else { return }
        let isInUse = [record.belongings.weapon, record.weaponry.nextWeapon].contains(index)
        if isInUse, record.belongings[index] == 1 {
            engine.print("Can't drop current weapon\n", to: player, level: .high)
            return
        }
        try throwItem(index, from: player, in: &engine)
        self[player: player]?.belongings[index] -= 1
    }

    // MARK: Changing weapons

    /// Makes the weapon that a player has chosen the current one, once the old one is put away (`ChangeWeapon`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func changeWeapon(
        of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        if let time = self[player: player]?.weaponry.grenadeTime, time != 0 {
            // A live grenade falls out of the hand.
            let now = level.time
            self[player: player]?.weaponry.grenadeTime = now
            self[player: player]?.weaponry.sound = .none
            try throwGrenade(by: player, isHeld: false, in: &engine)
            self[player: player]?.weaponry.grenadeTime = 0
        }
        guard var record = self[player: player] else { return }
        let index = record.weaponry.nextWeapon
        let item = index.map { items[$0] }
        record.belongings.lastWeapon = record.belongings.weapon
        record.belongings.weapon = index
        record.weaponry.nextWeapon = nil
        record.weaponry.machineGunShots = 0
        record.weaponry.ammunition = item?.ammunition.flatMap { items.index(named: $0) }
        if item != nil { record.weaponry.phase = .activating }
        self[player: player] = record
        if engine[player].state.model == Self.playerModel {
            // The machines of the others find the weapon's model by this number.
            engine[player].state.skin = UInt32(player.index - 1) | UInt32(item?.weaponModel ?? 0) << 8
        }
        guard let item else {
            engine[player: player]?.state.gunModel = .none
            return
        }
        engine[player: player]?.state.gunFrame = 0
        let model = engine.modelIndex(named: item.viewModel ?? "")
        engine[player: player]?.state.gunModel = model
        let frames = PlayerFrames.weaponChange(isDucking: isDucking(player, in: engine))
        startAnimation(from: frames.lowerBound, to: frames.upperBound, .pain, of: player, in: &engine)
    }

    /// Chooses the best weapon for which a player has ammunition (`NoAmmoWeaponChange`).
    ///
    /// - Parameter player: The player.
    private mutating func chooseLoadedWeapon(for player: EntityNumber) {
        guard let belongings = self[player: player]?.belongings else { return }
        let choice = Self.fallbackWeapons.first { choice in
            guard let weapon = items.index(named: choice.weapon),
                let ammunition = items.index(named: choice.ammunition)
            else { return false }
            let count = belongings[ammunition]
            // Any number but zero counts as ammunition, except for the super shotgun.
            return belongings[weapon] != 0 && (choice.minimum > 1 ? count >= choice.minimum : count != 0)
        }
        let weapon = items.index(named: choice?.weapon ?? "Blaster")
        self[player: player]?.weaponry.nextWeapon = weapon
    }

    /// Lets a player hear that the weapon is empty, once a second, and chooses another.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func clickEmpty(by player: EntityNumber, in engine: inout some GameEngine) {
        if level.time >= self[player].nextPain {
            engine.play("weapons/noammo.wav", of: player, on: .voice)
            self[player].nextPain = level.time + 1
        }
        chooseLoadedWeapon(for: player)
    }

    // MARK: Thinking

    /// Lets a player's weapon do what it does in a frame (`Think_Weapon`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func thinkWithWeapon(
        of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        if self[player].health < 1 {
            // The dead put their weapon away.
            self[player: player]?.weaponry.nextWeapon = nil
            try changeWeapon(of: player, in: &engine)
        }
        guard let index = self[player: player]?.belongings.weapon, let weapon = items[index].weapon else { return }
        switch weapon {
        case .handGrenade: try thinkWithGrenade(of: player, in: &engine)
        case .added(let action):
            let rules = rules
            try rules.thinkWithWeapon(of: player, action, world: &self, engine: &engine)
        case .blaster: try run(.blaster, weapon, of: player, in: &engine)
        case .shotgun: try run(.shotgun, weapon, of: player, in: &engine)
        case .superShotgun: try run(.superShotgun, weapon, of: player, in: &engine)
        case .machineGun: try run(.machineGun, weapon, of: player, in: &engine)
        case .chaingun: try run(.chaingun, weapon, of: player, in: &engine)
        case .grenadeLauncher: try run(.grenadeLauncher, weapon, of: player, in: &engine)
        case .rocketLauncher: try run(.rocketLauncher, weapon, of: player, in: &engine)
        case .hyperblaster: try run(.hyperblaster, weapon, of: player, in: &engine)
        case .railgun: try run(.railgun, weapon, of: player, in: &engine)
        case .bfg: try run(.bfg, weapon, of: player, in: &engine)
        }
    }

    // MARK: Animation

    /// Returns whether a player ducks.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if so.
    func isDucking(_ player: EntityNumber, in engine: borrowing some GameEngine) -> Bool {
        engine[player: player]?.state.movement.flags.contains(.ducked) ?? false
    }

    /// Starts an animation of a player's body.
    ///
    /// - Parameters:
    ///   - start: The frame that is shown now. The end of the server frame moves on from it.
    ///   - end: The last frame.
    ///   - priority: How important it is.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func startAnimation(
        from start: Int32, to end: Int32, _ priority: AnimationPriority, of player: EntityNumber,
        in engine: inout some GameEngine
    ) {
        self[player: player]?.animation.priority = priority
        self[player: player]?.animation.end = end
        engine[player].state.frame = UInt16(truncatingIfNeeded: start)
    }
}
