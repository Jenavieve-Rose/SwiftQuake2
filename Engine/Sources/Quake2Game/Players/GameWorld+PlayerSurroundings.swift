// SPDX-License-Identifier: GPL-2.0-or-later
// P_FallingDamage and P_WorldEffects of id's game/p_view.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Falling

    /// Lets a player feel the ground after a fall, and be hurt by a long one (`P_FallingDamage`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func land(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard engine[player].state.model == Self.playerModel, self[player].movement != .noClip,
            let force = landingForce(of: player), force >= 1
        else { return }
        if force < 15 {
            engine[player].state.event = .footstep
            return
        }
        self[player: player]?.view.fallDepth = min(Float(Double(force) * 0.5), 40)
        let newFallEnd = level.time(after: Self.fallKickTime)
        self[player: player]?.view.fallEnd = newFallEnd
        guard force > 30 else {
            engine[player].state.event = .shortFall
            return
        }
        if self[player].health > 0 { engine[player].state.event = force >= 55 ? .farFall : .fall }
        // The fall has a sound of its own, so the cry of pain is left out.
        self[player].nextPain = level.time
        if engine.isDeathmatch, engine.deathmatchRules.contains(.noFallingDamage) { return }
        let damage = max(Int32(truncatingLikeX86: Double((force - 30) / 2)), 1)
        let hit = Hit(
            from: .world, at: engine[player].state.origin, along: SIMD3(0, 0, 1), damage: damage, cause: .falling)
        try hurt(player, by: hit, in: &engine)
    }

    /// Returns how hard a player has just landed.
    ///
    /// - Parameter player: The player.
    /// - Returns: The force, of which more than 30 hurts; or `nil` if the player didn't land, or landed in water.
    private func landingForce(of player: EntityNumber) -> Float? {
        guard let old = self[player: player]?.oldVelocity.z else { return nil }
        let new = self[player].velocity.z
        let isOnGround = self[player].ground != nil
        var change = new - old
        if old < 0, new > old, !isOnGround {
            // Something in the air has slowed the fall.
            change = old
        } else if !isOnGround {
            return nil
        }
        let force = Float(Double(change * change) * 0.0001)
        return switch self[player].liquidDepth {
        case 3: nil
        case 2: Float(Double(force) * 0.25)
        case 1: Float(Double(force) * 0.5)
        default: force
        }
    }

    // MARK: Liquids

    /// Lets a player get wet, run out of air, and burn in lava and slime (`P_WorldEffects`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func sufferSurroundings(
        _ player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard self[player].movement != .noClip else {
            self[player].airEnd = level.time + 12
            return
        }
        let depth = self[player].liquidDepth
        let oldDepth = self[player: player]?.oldLiquidDepth ?? 0
        self[player: player]?.oldLiquidDepth = depth
        try hearLiquid(player, from: oldDepth, to: depth, in: &engine)
        if depth == 3 {
            try holdBreath(player, in: &engine)
        } else {
            self[player].airEnd = level.time + 12
            self[player].damage = 2
        }
        try burn(player, depth: depth, in: &engine)
    }

    /// Lets a player be heard who goes into a liquid or comes out of it.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - old: How deep the player was in the frame before, from 0 to 3.
    ///   - new: How deep the player is now.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func hearLiquid(
        _ player: EntityNumber, from old: Int32, to new: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        let place = engine[player].state.origin
        let liquid = self[player].liquid
        if old == 0, new != 0 {
            try makeNoise(.player, by: player, at: place, in: &engine)
            if liquid.contains(.lava) {
                engine.play("player/lava_in.wav", of: player, on: .body)
            } else if !liquid.isDisjoint(with: [.slime, .water]) {
                engine.play("player/watr_in.wav", of: player, on: .body)
            }
            self[player].flags.insert(.isInLiquid)
            // The next hit can be heard at once.
            self[player].nextLiquidDamage = level.time - 1
        }
        if old != 0, new == 0 {
            try makeNoise(.player, by: player, at: place, in: &engine)
            engine.play("player/watr_out.wav", of: player, on: .body)
            self[player].flags.remove(.isInLiquid)
        }
        if old != 3, new == 3 { engine.play("player/watr_un.wav", of: player, on: .body) }
        guard old == 3, new != 3 else { return }
        if self[player].airEnd < level.time {
            engine.play("player/gasp1.wav", of: player, on: .voice)
            try makeNoise(.player, by: player, at: place, in: &engine)
        } else if self[player].airEnd < level.time + 11 {
            engine.play("player/gasp2.wav", of: player, on: .voice)
        }
    }

    /// Lets a player under water breathe with the right things, or drown without air.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func holdBreath(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard let record = self[player: player] else { return }
        let now = Float(level.frameNumber)
        if record.breatherEnd > now || record.environmentSuitEnd > now {
            self[player].airEnd = level.time + 10
            if Int32(truncatingLikeX86: Double(record.breatherEnd - now)) % 25 == 0 {
                let name = record.breathesOut ? "player/u_breath2.wav" : "player/u_breath1.wav"
                engine.play(name, of: player)
                self[player: player]?.breathesOut.toggle()
                try makeNoise(.player, by: player, at: engine[player].state.origin, in: &engine)
            }
        }
        guard self[player].airEnd < level.time, record.nextDrownTime < level.time, self[player].health > 0 else {
            return
        }
        let newNextDrownTime = level.time + 1
        self[player: player]?.nextDrownTime = newNextDrownTime
        // It hurts more and more.
        let damage = min(self[player].damage + 2, 15)
        self[player].damage = damage
        if self[player].health <= damage {
            engine.play("player/drown1.wav", of: player, on: .voice)
        } else {
            let name = random.next() & 1 != 0 ? "*gurp1.wav" : "*gurp2.wav"
            engine.play(name, of: player, on: .voice)
        }
        self[player].nextPain = level.time
        let hit = Hit(
            from: .world, at: engine[player].state.origin, damage: damage, options: .ignoresArmor, cause: .water)
        try hurt(player, by: hit, in: &engine)
    }

    /// Lets lava and slime hurt a player.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - depth: How deep the player is in, from 0 to 3.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func burn(
        _ player: EntityNumber, depth: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard depth != 0, let record = self[player: player] else { return }
        let now = Float(level.frameNumber)
        let hasSuit = record.environmentSuitEnd > now
        let liquid = self[player].liquid
        if liquid.contains(.lava) {
            if self[player].health > 0, self[player].nextPain <= level.time, record.invulnerabilityEnd < now {
                let name = random.next() & 1 != 0 ? "player/burn1.wav" : "player/burn2.wav"
                engine.play(name, of: player, on: .voice)
                self[player].nextPain = level.time + 1
            }
            let hit = Hit(
                from: .world, at: engine[player].state.origin, damage: hasSuit ? depth : 3 * depth, cause: .lava)
            try hurt(player, by: hit, in: &engine)
        }
        if liquid.contains(.slime), !hasSuit {
            let hit = Hit(from: .world, at: engine[player].state.origin, damage: depth, cause: .slime)
            try hurt(player, by: hit, in: &engine)
        }
    }
}
