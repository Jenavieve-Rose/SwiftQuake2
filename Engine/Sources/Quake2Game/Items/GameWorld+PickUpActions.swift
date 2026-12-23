// SPDX-License-Identifier: GPL-2.0-or-later
// The pickup functions of itemlist, Pickup_Armor, Pickup_PowerArmor and ArmorIndex of id's game/g_items.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets a player pick up an item.
    ///
    /// - Parameters:
    ///   - number: The entity that is the item.
    ///   - player: The player.
    ///   - action: What picking it up does.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the player took it.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func pickUp(
        _ number: EntityNumber, by player: EntityNumber, _ action: PickUpAction, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        guard let index = self[number].item else { return false }
        let delay = Float(items[index].quantity)
        switch action {
        case .armor: return pickUpArmor(number, index, by: player, in: &engine)
        case .powerArmor: return try pickUpPowerArmor(number, index, by: player, in: &engine)
        case .ammunition: return pickUpAmmunition(number, index, by: player, in: &engine)
        case .powerUp: return try pickUpPowerUp(number, index, by: player, in: &engine)
        case .key: return pickUpKey(number, index, by: player, in: engine)
        case .health: return pickUpHealth(number, by: player, in: &engine)
        case .ancientHead:
            self[player].maximumHealth += 2
            respawnLater(number, after: delay, in: &engine)
        case .adrenaline:
            if !engine.isDeathmatch { self[player].maximumHealth += 1 }
            self[player].health = max(self[player].health, self[player].maximumHealth)
            respawnLater(number, after: delay, in: &engine)
        case .bandolier:
            let limits = AmmunitionLimits(bullets: 250, shells: 150, cells: 250, slugs: 75)
            return pickUpContainer(number, limits: limits, with: ["Bullets", "Shells"], by: player, in: &engine)
        case .pack:
            let limits = AmmunitionLimits(
                bullets: 300, shells: 200, rockets: 100, grenades: 100, cells: 300, slugs: 100)
            let names = ["Bullets", "Shells", "Cells", "Grenades", "Rockets", "Slugs"]
            return pickUpContainer(number, limits: limits, with: names, by: player, in: &engine)
        case .weapon: return false  // Pickup_Weapon is in p_weapon.c, which Phase 8 ports.
        case .added(let action):
            let rules = rules
            return try rules.pickUp(number, by: player, action, world: &self, engine: &engine)
        }
        return true
    }

    // MARK: Armour

    /// Returns the armour that a player wears (`ArmorIndex`).
    ///
    /// - Parameter number: The player.
    /// - Returns: The first of the jacket, the combat and the body armour of which the player has some, or `nil`.
    func armor(of number: EntityNumber) -> ItemIndex? {
        guard let belongings = self[player: number]?.belongings else { return nil }
        return ["Jacket Armor", "Combat Armor", "Body Armor"].compactMap { items.index(named: $0) }
            .first { belongings[$0] > 0 }
    }

    /// Lets a player put on armour (`Pickup_Armor`).
    ///
    /// Of two kinds the better one is worn, and gets a share of the other.
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - index: Which armour.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if the player's armour wouldn't get better.
    private mutating func pickUpArmor(
        _ number: EntityNumber, _ index: ItemIndex, by player: EntityNumber, in engine: inout some GameEngine
    ) -> Bool {
        guard var belongings = self[player: player]?.belongings else { return false }
        let old = armor(of: player)
        if items[index].isArmorShard {
            if let old {
                belongings[old] += 2
            } else if let jacket = items.index(named: "Jacket Armor") {
                belongings[jacket] = 2
            }
        } else if let new = items[index].armor {
            if let old, let worn = items[old].armor {
                guard combine(new, index, with: worn, old, in: &belongings) else { return false }
            } else {
                belongings[index] = new.baseCount
            }
        }
        self[player: player]?.belongings = belongings
        respawnLater(number, after: 20, in: &engine)
        return true
    }

    /// Makes one armour of the one that a player wears and a new one.
    ///
    /// - Parameters:
    ///   - new: How the new armour protects.
    ///   - index: The new armour.
    ///   - worn: How the old armour protects.
    ///   - old: The old armour.
    ///   - belongings: What the player carries.
    /// - Returns: `false` if the old armour stays as it is.
    private func combine(
        _ new: ArmorKind, _ index: ItemIndex, with worn: ArmorKind, _ old: ItemIndex, in belongings: inout Belongings
    ) -> Bool {
        if new.normalProtection > worn.normalProtection {
            let share = worn.normalProtection / new.normalProtection
            let saved = Int32(truncatingLikeX86: Double(share * Float(belongings[old])))
            belongings[old] = 0
            belongings[index] = min(new.baseCount + saved, new.maximumCount)
            return true
        }
        let share = new.normalProtection / worn.normalProtection
        let saved = Int32(truncatingLikeX86: Double(share * Float(new.baseCount)))
        let count = min(belongings[old] + saved, worn.maximumCount)
        guard belongings[old] < count else { return false }
        belongings[old] = count
        return true
    }

    /// Returns the power armour that a player has turned on (`PowerArmorType`).
    ///
    /// - Parameter number: The player.
    /// - Returns: The shield if the player has both.
    func powerArmor(of number: EntityNumber) -> PowerArmor {
        guard let belongings = self[player: number]?.belongings, self[number].flags.contains(.powerArmor) else {
            return .none
        }
        if let shield = items.index(named: "Power Shield"), belongings[shield] > 0 { return .shield }
        if let screen = items.index(named: "Power Screen"), belongings[screen] > 0 { return .screen }
        return .none
    }

    /// Lets a player take a power armour (`Pickup_PowerArmor`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - index: Which power armour.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true`, since it is always taken.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func pickUpPowerArmor(
        _ number: EntityNumber, _ index: ItemIndex, by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        let count = self[player: player]?.belongings[index] ?? 0
        self[player: player]?.belongings[index] += 1
        guard engine.isDeathmatch else { return true }
        respawnLater(number, after: Float(items[index].quantity), in: &engine)
        if count == 0 { try useItem(index, by: player, in: &engine) }
        return true
    }
}
