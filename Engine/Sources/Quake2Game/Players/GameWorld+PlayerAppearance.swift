// SPDX-License-Identifier: GPL-2.0-or-later
// G_SetClientEffects, G_SetClientSound and G_SetClientFrame of id's game/p_view.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets a player's body shine for the armour and the power-ups that work (`G_SetClientEffects`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    func showEffects(on player: EntityNumber, in engine: inout some GameEngine) {
        engine[player].state.effects = []
        engine[player].state.renderFlags = []
        guard self[player].health > 0, level.intermissionStart == 0, let record = self[player: player] else { return }
        if self[player].powerArmorGlowEnd > level.time {
            switch powerArmor(of: player) {
            case .none: break
            case .screen: engine[player].state.effects.insert(.powerScreen)
            case .shield:
                engine[player].state.effects.insert(.colorShell)
                engine[player].state.renderFlags.insert(.greenShell)
            }
        }
        for (end, effect) in [(record.quadEnd, EntityEffects.quad), (record.invulnerabilityEnd, .invulnerable)] {
            let remaining = end - Float(level.frameNumber)
            if remaining > 0, isPowerUpShown(Int32(truncatingLikeX86: Double(remaining))) {
                engine[player].state.effects.insert(effect)
            }
        }
        if self[player].flags.contains(.godMode) {
            // Everyone sees who cheats.
            engine[player].state.effects.insert(.colorShell)
            engine[player].state.renderFlags.formUnion([.redShell, .greenShell, .blueShell])
        }
    }

    /// Lets a player's weapon hum, and tells the player of new objectives (`G_SetClientSound`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func playSounds(of player: EntityNumber, in engine: inout some GameEngine) {
        guard var belongings = self[player: player]?.belongings else { return }
        if belongings.toldObjectiveChanges != session.objectiveChangeCount {
            belongings.toldObjectiveChanges = session.objectiveChangeCount
            belongings.objectiveBlinks = 1
        }
        // The computer beeps three times at most.
        if 1...3 ~= belongings.objectiveBlinks, level.frameNumber & 63 == 0 {
            belongings.objectiveBlinks += 1
            let sound = engine.soundIndex(named: "misc/pc_up.wav")
            engine.play(SoundRequest(sound, of: player, on: .voice, attenuation: 3))
        }
        self[player: player]?.belongings = belongings
        let isBurning = self[player].liquidDepth != 0 && !self[player].liquid.isDisjoint(with: [.lava, .slime])
        if isBurning {
            engine[player].state.sound = engine.soundIndex(named: "player/fry.wav")
            return
        }
        switch belongings.weapon.flatMap({ items[$0].weapon }) {
        case .railgun: engine[player].state.sound = engine.soundIndex(named: "weapons/rg_hum.wav")
        case .bfg: engine[player].state.sound = engine.soundIndex(named: "weapons/bfg_hum.wav")
        default: engine[player].state.sound = self[player: player]?.weaponry.sound ?? .none
        }
    }

    /// Shows the next frame of a player's body (`G_SetClientFrame`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - isRunning: Whether the player moves along the ground.
    ///   - engine: What the game can ask of the server.
    mutating func animate(_ player: EntityNumber, isRunning: Bool, in engine: inout some GameEngine) {
        guard engine[player].state.model == Self.playerModel, var animation = self[player: player]?.animation else {
            return
        }
        let isDucking = isDucking(player, in: engine)
        let isInAir = self[player].ground == nil
        let isInterrupted =
            isDucking != animation.isDucking && animation.priority < .death
            || isRunning != animation.isRunning && animation.priority == .basic
            || isInAir && animation.priority <= .wave
        let frame = Int32(engine[player].state.frame)
        if !isInterrupted {
            let goesBack = animation.priority == .reverse
            if goesBack ? frame > animation.end : frame < animation.end {
                engine[player].state.frame = UInt16(truncatingIfNeeded: goesBack ? frame - 1 : frame + 1)
                return
            }
            if animation.priority == .death { return }
            if animation.priority == .jump {
                if isInAir { return }
                animation.priority = .wave
                animation.end = PlayerFrames.jumpDown.upperBound
                engine[player].state.frame = UInt16(PlayerFrames.jumpDown.lowerBound)
                self[player: player]?.animation = animation
                return
            }
        }
        let frames =
            isInAir
            ? PlayerFrames.jumpUp
            : isRunning
                ? isDucking ? PlayerFrames.duckedWalk : PlayerFrames.run
                : isDucking ? PlayerFrames.duckedStand : PlayerFrames.stand
        animation.priority = isInAir ? .jump : .basic
        animation.isDucking = isDucking
        animation.isRunning = isRunning
        animation.end = frames.upperBound
        if !isInAir || frame != frames.upperBound { engine[player].state.frame = UInt16(frames.lowerBound) }
        self[player: player]?.animation = animation
    }
}
