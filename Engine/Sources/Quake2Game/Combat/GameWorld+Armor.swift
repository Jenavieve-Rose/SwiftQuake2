// SPDX-License-Identifier: GPL-2.0-or-later
// CheckPowerArmor and CheckArmor of id's game/g_combat.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets the power armour take part of a hit (`CheckPowerArmor`).
    ///
    /// - Parameters:
    ///   - target: Whom the hit hits.
    ///   - hit: The hit.
    ///   - damage: How much of its damage is left.
    ///   - engine: What the game can ask of the server.
    /// - Returns: How much the armour took.
    mutating func usePowerArmor(
        of target: EntityNumber, against hit: Hit, damage: Int32, in engine: inout some GameEngine
    ) -> Int32 {
        guard damage != 0, !hit.options.contains(.ignoresArmor) else { return 0 }
        let cells = items.index(named: "Cells")
        let kind: PowerArmor
        let charge: Int32
        if let player = self[player: target], let cells {
            kind = powerArmor(of: target)
            charge = player.belongings[cells]
        } else if engine[target].flags.contains(.monster) {
            kind = self[target].monster.powerArmor
            charge = self[target].monster.powerArmorCharge
        } else {
            return 0
        }
        guard kind != .none, charge != 0 else { return 0 }
        if kind == .screen, !isInFront(hit.point, of: target, in: engine) { return 0 }
        let damageForCell: Int32 = kind == .screen ? 1 : 2
        let share = kind == .screen ? damage / 3 : (2 &* damage) / 3
        let taken = min(charge &* damageForCell, share)
        // The effect is shown even if a very small hit leaves the armour nothing to take.
        showHit(kind == .screen ? .screenSparks : .shieldSparks, at: hit.point, normal: hit.normal, in: &engine)
        self[target].powerArmorGlowEnd = level.time(after: 0.2)
        if isPlayer(target), let cells {
            self[player: target]?.belongings[cells] -= taken / damageForCell
        } else {
            self[target].monster.powerArmorCharge -= taken / damageForCell
        }
        return taken
    }

    /// Lets the armour of a player take part of a hit (`CheckArmor`).
    ///
    /// - Parameters:
    ///   - target: Whom the hit hits.
    ///   - hit: The hit.
    ///   - damage: How much of its damage is left.
    ///   - sparks: What the hit looks like on armour.
    ///   - engine: What the game can ask of the server.
    /// - Returns: How much the armour took.
    mutating func useArmor(
        of target: EntityNumber, against hit: Hit, damage: Int32, sparks: TemporaryEntity.Kind,
        in engine: inout some GameEngine
    ) -> Int32 {
        guard damage != 0, !hit.options.contains(.ignoresArmor), let index = armor(of: target),
            let armor = items[index].armor, let left = self[player: target]?.belongings[index]
        else { return 0 }
        let protection = hit.options.contains(.isEnergy) ? armor.energyProtection : armor.normalProtection
        let wanted = Int32(truncatingLikeX86: Double(protection * Float(damage)).rounded(.up))
        let taken = min(wanted, left)
        guard taken != 0 else { return 0 }
        self[player: target]?.belongings[index] = left - taken
        showHit(sparks, at: hit.point, normal: hit.normal, in: &engine)
        return taken
    }

    /// Returns whether a point is in front of an entity, where it looks and its power screen protects (`infront`).
    ///
    /// - Parameters:
    ///   - point: The point.
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it is within about 70 degrees of where the entity looks.
    func isInFront(
        _ point: SIMD3<Float>, of number: EntityNumber, in engine: borrowing some GameEngine
    ) -> Bool {
        let state = engine[number].state
        var way = point - state.origin
        way.normalize()
        return Double(way.dot(AngleAxes(angles: state.angles).forward)) > 0.3
    }
}
