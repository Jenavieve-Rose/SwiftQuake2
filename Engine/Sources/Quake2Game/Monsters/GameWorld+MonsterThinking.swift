// SPDX-License-Identifier: GPL-2.0-or-later
// monster_think, M_WorldEffects, M_SetEffects and the functions of the flies of id's game/g_monster.c.
import Foundation
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets a monster do what it does in a frame (`monster_think`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func thinkAsMonster(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try monster(number)?.showNextPicture(of: number, world: &self, engine: &engine)
        guard engine[number].isInUse else { return }
        if engine[number].linkCount != self[number].monster.linkCount {
            self[number].monster.linkCount = engine[number].linkCount
            checkGround(of: number, in: &engine)
        }
        checkDepth(of: number, in: &engine)
        try feelSurroundings(number, in: &engine)
        showMonsterEffects(of: number, in: &engine)
    }

    // MARK: Liquids

    /// Hurts a monster that has no air or is in slime or lava, and lets it splash (`M_WorldEffects`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func feelSurroundings(
        _ number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        if self[number].health > 0 { try breathe(number, in: &engine) }
        guard self[number].liquidDepth != 0 else {
            if self[number].flags.contains(.isInLiquid) {
                engine.play("player/watr_out.wav", of: number, on: .body)
                self[number].flags.remove(.isInLiquid)
            }
            return
        }
        if self[number].liquid.contains(.lava), !self[number].flags.contains(.ignoresLava) {
            try burn(number, damage: 10, delay: 0.2, cause: .lava, in: &engine)
        }
        if self[number].liquid.contains(.slime), !self[number].flags.contains(.ignoresSlime) {
            try burn(number, damage: 4, delay: 1, cause: .slime, in: &engine)
        }
        guard !self[number].flags.contains(.isInLiquid) else { return }
        if !engine[number].flags.contains(.deadMonster) { splash(number, in: &engine) }
        self[number].flags.insert(.isInLiquid)
        self[number].nextLiquidDamage = 0
    }

    /// Hurts a monster that has been under water for too long, or one that swims and has been out of it.
    ///
    /// - Parameters:
    ///   - number: The monster, which is alive.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func breathe(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let swims = self[number].flags.contains(.swims)
        let depth = self[number].liquidDepth
        if swims ? depth > 0 : depth < 3 {
            self[number].airEnd = level.time + (swims ? 9 : 12)
            return
        }
        guard self[number].airEnd < level.time, self[number].nextPain < level.time else { return }
        let seconds = Double(level.time - self[number].airEnd).rounded(.down)
        let damage = min(Int32(truncatingLikeX86: 2 + 2 * seconds), 15)
        let origin = engine[number].state.origin
        try hurt(
            number, by: Hit(from: .world, at: origin, damage: damage, options: .ignoresArmor, cause: .water),
            in: &engine)
        self[number].nextPain = level.time + 1
    }

    /// Hurts a monster in slime or lava, the more the deeper it is.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - damage: How much health it costs for each third of the monster that is in the liquid.
    ///   - delay: How many seconds pass until it is hurt again.
    ///   - cause: What the message about a death says.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func burn(
        _ number: EntityNumber, damage: Int32, delay: Double, cause: CauseOfDeath, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard self[number].nextLiquidDamage < level.time else { return }
        self[number].nextLiquidDamage = level.time(after: delay)
        let depth = self[number].liquidDepth
        let origin = engine[number].state.origin
        try hurt(number, by: Hit(from: .world, at: origin, damage: damage * depth, cause: cause), in: &engine)
    }

    /// Lets a monster be heard that has stepped into a liquid.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    private mutating func splash(_ number: EntityNumber, in engine: inout some GameEngine) {
        let liquid = self[number].liquid
        if liquid.contains(.lava) {
            let isFirst = Double(random.unitValue()) <= 0.5
            engine.play(isFirst ? "player/lava1.wav" : "player/lava2.wav", of: number, on: .body)
        } else if !liquid.isDisjoint(with: [.slime, .water]) {
            engine.play("player/watr_in.wav", of: number, on: .body)
        }
    }

    // MARK: Looks

    /// Shows whether a monster is being revived, and whether its power armour has been hit (`M_SetEffects`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    private func showMonsterEffects(of number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].state.effects.subtract([.colorShell, .powerScreen])
        engine[number].state.renderFlags.subtract([.redShell, .greenShell, .blueShell])
        if self[number].monster.flags.contains(.isBeingRevived) {
            engine[number].state.effects.insert(.colorShell)
            engine[number].state.renderFlags.insert(.redShell)
        }
        guard self[number].health > 0, self[number].powerArmorGlowEnd > level.time else { return }
        switch self[number].monster.powerArmor {
        case .none: break
        case .screen: engine[number].state.effects.insert(.powerScreen)
        case .shield:
            engine[number].state.effects.insert(.colorShell)
            engine[number].state.renderFlags.insert(.greenShell)
        }
    }

    // MARK: Flies

    /// Decides by chance whether flies come to a dead monster in a while (`M_FlyCheck`).
    ///
    /// - Parameter number: The dead monster.
    public mutating func planFlies(for number: EntityNumber) {
        guard self[number].liquidDepth == 0, Double(random.unitValue()) <= 0.5 else { return }
        self[number].think = .fliesArrive
        self[number].nextThink = level.time + 5 + 10 * random.unitValue()
    }

    /// Lets flies come to a dead monster, for a minute (`M_FliesOn`).
    ///
    /// - Parameters:
    ///   - number: The dead monster.
    ///   - engine: What the game can ask of the server.
    mutating func bringFlies(to number: EntityNumber, in engine: inout some GameEngine) {
        guard self[number].liquidDepth == 0 else { return }
        engine[number].state.effects.insert(.flies)
        engine[number].state.sound = engine.soundIndex(named: "infantry/inflies1.wav")
        self[number].think = .fliesLeave
        self[number].nextThink = level.time + 60
    }

    /// Lets the flies of a dead monster go (`M_FliesOff`).
    ///
    /// - Parameters:
    ///   - number: The dead monster.
    ///   - engine: What the game can ask of the server.
    func sendFliesAway(from number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].state.effects.remove(.flies)
        engine[number].state.sound = .none
    }
}
