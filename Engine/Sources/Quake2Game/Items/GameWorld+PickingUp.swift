// SPDX-License-Identifier: GPL-2.0-or-later
// Touch_Item, Pickup_Ammo, Add_Ammo, Pickup_Health, MegaHealth_think, Pickup_Key, Pickup_Powerup, Pickup_Adrenaline,
// Pickup_AncientHead, Pickup_Bandolier and Pickup_Pack of id's game/g_items.c.
import Quake2Foundation
import Quake2Networking

/// The statistics on a player's screen that items change (`STAT_`).
enum PlayerStatistic {
    /// The picture of the last item picked up (`STAT_PICKUP_ICON`).
    static let pickUpIcon = 7

    /// The name of the last item picked up (`STAT_PICKUP_STRING`).
    static let pickUpName = 8

    /// The item that the player has chosen (`STAT_SELECTED_ITEM`).
    static let selectedItem = 12
}

extension GameWorld {
    /// Lets a player pick up an item (`Touch_Item`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - other: What touches it. Only living players can take it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchItem(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard isPlayer(other), self[other].health >= 1, let index = self[number].item,
            let action = items[index].pickUp
        else { return }
        let item = items[index]
        let isTaken = try pickUp(number, by: other, action, in: &engine)
        if isTaken { showPickUp(of: number, item, index, to: other, in: &engine) }
        if self[number].spawnFlags & ItemSpawnFlags.targetsUsed == 0 {
            let entity = engine.reference(to: number)
            try useTargets(of: number, activator: other, in: &engine)
            // The item's own targets may have removed it. id's code then went on with an empty place.
            guard isPresent(entity, in: engine) else { return }
            self[number].spawnFlags |= ItemSpawnFlags.targetsUsed
        }
        guard isTaken else { return }
        let wasDropped = self[number].spawnFlags & (ItemSpawnFlags.dropped | ItemSpawnFlags.droppedByDead) != 0
        guard !(engine.isCooperative && item.flags.contains(.staysInCooperative)) || wasDropped else { return }
        if self[number].flags.contains(.respawns) {
            self[number].flags.remove(.respawns)
        } else {
            free(number, in: &engine)
        }
    }

    /// Shows a player what was picked up, with a flash and a sound.
    ///
    /// - Parameters:
    ///   - number: The entity that was the item.
    ///   - item: The item.
    ///   - index: Its number.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func showPickUp(
        of number: EntityNumber, _ item: Item, _ index: ItemIndex, to player: EntityNumber,
        in engine: inout some GameEngine
    ) {
        self[player: player]?.pickUpFlash = 0.25
        let icon = Int16(engine.imageIndex(named: item.icon))
        let name = Int16(ConfigStringIndex.item(index.rawValue).rawValue)
        engine[player: player]?.state.statistics[PlayerStatistic.pickUpIcon] = icon
        engine[player: player]?.state.statistics[PlayerStatistic.pickUpName] = name
        let end = level.time + 3
        self[player: player]?.pickUpMessageEnd = end
        if item.use != nil {
            self[player: player]?.belongings.selectedItem = index
            engine[player: player]?.state.statistics[PlayerStatistic.selectedItem] = Int16(index.rawValue)
        }
        if item.pickUp == .health {
            let kind: HealthKind =
                switch self[number].count {
                case 2: .small
                case 10: .medium
                case 25: .large
                default: .mega
                }
            engine.play(kind.sound, of: player, on: .item)
        } else if let sound = item.pickUpSound {
            engine.play(sound, of: player, on: .item)
        }
    }

    /// Hides an item of a deathmatch until it comes back, unless it was dropped.
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - delay: The seconds until it is back.
    ///   - dropped: The bits by which a dropped item is known.
    ///   - engine: What the game can ask of the server.
    mutating func respawnLater(
        _ number: EntityNumber, after delay: Float, unless dropped: Int32 = ItemSpawnFlags.dropped,
        in engine: inout some GameEngine
    ) {
        guard engine.isDeathmatch, self[number].spawnFlags & dropped == 0 else { return }
        hideItem(number, for: delay, in: &engine)
    }

    // MARK: Ammunition

    /// Gives a player ammunition (`Add_Ammo`).
    ///
    /// - Parameters:
    ///   - amount: How much.
    ///   - index: Which ammunition.
    ///   - player: The player.
    /// - Returns: `false` if the player can't carry more.
    mutating func addAmmunition(_ amount: Int32, of index: ItemIndex, to player: EntityNumber) -> Bool {
        guard let kind = items[index].ammunitionKind, var belongings = self[player: player]?.belongings else {
            return false
        }
        let most = belongings.limits[kind]
        guard belongings[index] != most else { return false }
        belongings[index] = min(belongings[index] &+ amount, most)
        self[player: player]?.belongings = belongings
        return true
    }

    /// Lets a player take ammunition (`Pickup_Ammo`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - index: Which ammunition.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if the player can't carry more.
    mutating func pickUpAmmunition(
        _ number: EntityNumber, _ index: ItemIndex, by player: EntityNumber, in engine: inout some GameEngine
    ) -> Bool {
        let item = items[index]
        let isWeapon = item.flags.contains(.weapon)
        let isEndless = isWeapon && engine.deathmatchRules.contains(.infiniteAmmunition)
        let own = self[number].count
        let amount = isEndless ? 1000 : own != 0 ? own : item.quantity
        guard let before = self[player: player]?.belongings else { return false }
        guard addAmmunition(amount, of: index, to: player) else { return false }
        if isWeapon, before[index] == 0, before.weapon != index,
            !engine.isDeathmatch || before.weapon == items.index(named: "Blaster")
        {
            self[player: player]?.nextWeapon = index
        }
        let dropped = ItemSpawnFlags.dropped | ItemSpawnFlags.droppedByDead
        respawnLater(number, after: 30, unless: dropped, in: &engine)
        return true
    }

    /// Lets a player carry more ammunition, and gives some (`Pickup_Bandolier` and `Pickup_Pack`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - limits: How much the player can carry from now on.
    ///   - names: The kinds of ammunition of which the player gets some.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true`, since it is always taken.
    mutating func pickUpContainer(
        _ number: EntityNumber, limits: AmmunitionLimits, with names: [String], by player: EntityNumber,
        in engine: inout some GameEngine
    ) -> Bool {
        self[player: player]?.belongings.limits.raise(to: limits)
        for name in names {
            guard let index = items.index(named: name) else { continue }
            _ = addAmmunition(items[index].quantity, of: index, to: player)
        }
        if let index = self[number].item { respawnLater(number, after: Float(items[index].quantity), in: &engine) }
        return true
    }

    // MARK: Health

    /// Lets a player take health (`Pickup_Health`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if the player is healthy enough.
    mutating func pickUpHealth(
        _ number: EntityNumber, by player: EntityNumber, in engine: inout some GameEngine
    ) -> Bool {
        let ignoresMaximum = self[number].style & Self.healthIgnoresMaximum != 0
        let maximum = self[player].maximumHealth
        if !ignoresMaximum, self[player].health >= maximum { return false }
        self[player].health &+= self[number].count
        if !ignoresMaximum { self[player].health = min(self[player].health, maximum) }
        if self[number].style & Self.healthWearsOff != 0 {
            self[number].think = .megaHealth
            self[number].nextThink = level.time + 5
            engine[number].owner = engine.reference(to: player)
            self[number].flags.insert(.respawns)
            engine[number].flags.insert(.hidden)
            engine[number].solidity = .none
        } else {
            respawnLater(number, after: 30, in: &engine)
        }
        return true
    }

    /// Takes away a point of the health above the usual, each second (`MegaHealth_think`).
    ///
    /// - Parameters:
    ///   - number: The item, which is hidden meanwhile.
    ///   - engine: What the game can ask of the server.
    mutating func wearOffHealth(_ number: EntityNumber, in engine: inout some GameEngine) {
        if let owner = engine.entity(engine[number].owner), self[owner].health > self[owner].maximumHealth {
            self[number].nextThink = level.time + 1
            self[owner].health -= 1
            return
        }
        if engine.isDeathmatch, self[number].spawnFlags & ItemSpawnFlags.dropped == 0 {
            hideItem(number, for: 20, in: &engine)
        } else {
            free(number, in: &engine)
        }
    }

    // MARK: Keys and power-ups

    /// Lets a player take a key (`Pickup_Key`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - index: Which key.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if a player of a co-operative game has it already.
    mutating func pickUpKey(
        _ number: EntityNumber, _ index: ItemIndex, by player: EntityNumber, in engine: borrowing some GameEngine
    ) -> Bool {
        guard engine.isCooperative else {
            self[player: player]?.belongings[index] += 1
            return true
        }
        guard let belongings = self[player: player]?.belongings else { return false }
        if self[number].className == "key_power_cube" {
            let cube = (self[number].spawnFlags & 0xFF00) >> 8
            guard belongings.powerCubes & cube == 0 else { return false }
            self[player: player]?.belongings[index] += 1
            self[player: player]?.belongings.powerCubes |= cube
        } else {
            guard belongings[index] == 0 else { return false }
            self[player: player]?.belongings[index] = 1
        }
        return true
    }

    /// Lets a player take a power-up (`Pickup_Powerup`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - index: Which power-up.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if the player has as many as the skill allows.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func pickUpPowerUp(
        _ number: EntityNumber, _ index: ItemIndex, by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        guard let count = self[player: player]?.belongings[index] else { return false }
        let item = items[index]
        let skill = engine.value(of: "skill")
        if skill == 1 && count >= 2 || skill >= 2 && count >= 1 { return false }
        if engine.isCooperative, item.flags.contains(.staysInCooperative), count > 0 { return false }
        self[player: player]?.belongings[index] += 1
        guard engine.isDeathmatch else { return true }
        respawnLater(number, after: Float(item.quantity), in: &engine)
        let isDroppedQuad = item.use == .quad && self[number].spawnFlags & ItemSpawnFlags.droppedByDead != 0
        if isDroppedQuad {
            let left = Double(self[number].nextThink - level.time) / LevelState.frameTime
            quadFramesLeft = Int32(truncatingLikeX86: left)
        }
        if isDroppedQuad || engine.deathmatchRules.contains(.instantPowerUps) {
            try useItem(index, by: player, in: &engine)
        }
        return true
    }
}
