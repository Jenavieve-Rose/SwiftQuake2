// SPDX-License-Identifier: GPL-2.0-or-later
// Weapon_HyperBlaster_Fire, Machinegun_Fire, Chaingun_Fire, weapon_shotgun_fire and weapon_supershotgun_fire of id's
// game/p_weapon.c.
import Foundation
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Shotguns

    /// Fires the shotgun (`weapon_shotgun_fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireShotgun(by player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if engine[player: player]?.state.gunFrame == 9 { return showNextFrame(of: player, in: &engine) }
        let axes = aim(of: player)
        kickView(of: player, along: axes, back: 2, up: 2)
        let start = muzzle(of: player, at: SIMD3(0, 8, eyeHeight(of: player)), along: axes, in: engine)
        let factor: Int32 = hasQuad(player) ? 4 : 1
        let pellet = Bullet(
            damage: 4 * factor, knockback: 8 * factor, spread: SIMD2(500, 500), impact: .shotgun, cause: .shotgun)
        var forward = axes.forward
        for _ in 0..<12 { try fire(pellet, from: player, at: start, along: &forward, in: &engine) }
        try finishShot(of: player, .shotgun, at: start, using: 1, in: &engine)
    }

    /// Fires both barrels of the super shotgun, each a little to its side (`weapon_supershotgun_fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireSuperShotgun(
        by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let axes = aim(of: player)
        kickView(of: player, along: axes, back: 2, up: 2)
        let start = muzzle(of: player, at: SIMD3(0, 8, eyeHeight(of: player)), along: axes, in: engine)
        let factor: Int32 = hasQuad(player) ? 4 : 1
        let pellet = Bullet(
            damage: 6 * factor, knockback: 12 * factor, spread: Bullet.pelletSpread, impact: .shotgun,
            cause: .superShotgun)
        for yaw: Float in [-5, 5] {
            // The aim is read anew for each barrel, as in id's code: it doesn't change between them.
            var direction = aim(of: player, turnedBy: SIMD3(0, yaw, 0)).forward
            for _ in 0..<10 { try fire(pellet, from: player, at: start, along: &direction, in: &engine) }
        }
        try finishShot(of: player, .superShotgun, at: start, using: 2, in: &engine)
    }

    // MARK: Guns that go on while the trigger is down

    /// Fires the hyperblaster, whose muzzle turns (`Weapon_HyperBlaster_Fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireHyperblaster(
        by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[player: player]?.weaponry.sound = engine.soundIndex(named: "weapons/hyprbl1a.wav")
        guard let record = self[player: player], let frame = engine[player: player]?.state.gunFrame else { return }
        if !record.buttons.contains(.attack) {
            showNextFrame(of: player, in: &engine)
        } else {
            if loadedAmmunition(of: player) == 0 {
                clickEmpty(by: player, in: &engine)
            } else {
                let turn = Double(Float(Double((Int32(frame) - 5) * 2) * Double.pi / 6))
                try fireBlaster(
                    by: player, shiftedBy: SIMD3(Float(-4 * sin(turn)), 0, Float(4 * cos(turn))),
                    damage: engine.isDeathmatch ? 15 : 20, isHyper: true,
                    effects: frame == 6 || frame == 9 ? .hyperblaster : [], in: &engine)
                useAmmunition(1, of: player, in: engine)
                startAttackAnimation(of: player, stepsBack: 1, in: &engine)
            }
            showNextFrame(of: player, in: &engine)
            if engine[player: player]?.state.gunFrame == 12, loadedAmmunition(of: player) != 0 {
                engine[player: player]?.state.gunFrame = 6
            }
        }
        if engine[player: player]?.state.gunFrame == 12 {
            engine.play("weapons/hyprbd1a.wav", of: player)
            self[player: player]?.weaponry.sound = .none
        }
    }

    /// Fires the machine gun, which rises while it fires (`Machinegun_Fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireMachineGun(
        by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let record = self[player: player] else { return }
        guard record.buttons.contains(.attack) else {
            self[player: player]?.weaponry.machineGunShots = 0
            showNextFrame(of: player, in: &engine)
            return
        }
        let newGunFrame: UInt8 = engine[player: player]?.state.gunFrame == 5 ? 4 : 5
        engine[player: player]?.state.gunFrame = newGunFrame
        guard loadedAmmunition(of: player) >= 1 else {
            engine[player: player]?.state.gunFrame = 6
            clickEmpty(by: player, in: &engine)
            return
        }
        var view = record.view
        for axis in 1..<3 { shake(&view, axis) }
        view.kickOrigin.x = Float(random.signedValue() * 0.35)
        view.kickAngles.x = Float(Double(record.weaponry.machineGunShots) * -1.5)
        self[player: player]?.view = view
        if !engine.isDeathmatch {
            self[player: player]?.weaponry.machineGunShots = min(record.weaponry.machineGunShots + 1, 9)
        }
        let axes = aim(of: player, turnedBy: view.kickAngles)
        let start = muzzle(of: player, at: SIMD3(0, 8, eyeHeight(of: player)), along: axes, in: engine)
        let factor: Int32 = hasQuad(player) ? 4 : 1
        let bullet = Bullet(
            damage: 8 * factor, knockback: 2 * factor, spread: Bullet.bulletSpread, cause: .machineGun)
        var forward = axes.forward
        try fire(bullet, from: player, at: start, along: &forward, in: &engine)
        flash(.machineGun, of: player, in: &engine)
        try makeNoise(.weapon, by: player, at: start, in: &engine)
        useAmmunition(1, of: player, in: engine)
        let stepsBack = Int32(truncatingLikeX86: Double(random.unitValue()) + 0.25)
        startAttackAnimation(of: player, stepsBack: stepsBack, in: &engine)
    }

    /// Shakes the view a little along one axis and around it.
    ///
    /// - Parameters:
    ///   - view: The view.
    ///   - axis: The axis, from 0 to 2.
    private mutating func shake(_ view: inout PlayerViewState, _ axis: Int) {
        view.kickOrigin[axis] = Float(random.signedValue() * 0.35)
        view.kickAngles[axis] = Float(random.signedValue() * 0.7)
    }

    /// Fires the chaingun, which turns faster and faster (`Chaingun_Fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireChaingun(by player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard let frame = turnChaingun(of: player, in: &engine), let record = self[player: player] else { return }
        startAttackAnimation(of: player, stepsBack: Int32(frame & 1), in: &engine)
        let isTriggerDown = record.buttons.contains(.attack)
        let wanted: Int32 = frame <= 9 ? 1 : frame > 14 ? 3 : isTriggerDown ? 2 : 1
        let shots = min(wanted, loadedAmmunition(of: player))
        guard shots != 0 else { return clickEmpty(by: player, in: &engine) }
        var view = record.view
        for axis in 0..<3 { shake(&view, axis) }
        self[player: player]?.view = view
        let factor: Int32 = hasQuad(player) ? 4 : 1
        let bullet = Bullet(
            damage: (engine.isDeathmatch ? 6 : 8) * factor, knockback: 2 * factor, spread: Bullet.bulletSpread,
            cause: .chaingun)
        var start = SIMD3<Float>.zero
        for _ in 0..<max(shots, 0) {
            let axes = aim(of: player)
            let side = Float(7 + random.signedValue() * 4)
            let up = Float(random.signedValue() * 4)
            let distance = SIMD3(0, side, up + Float(self[player].viewHeight) - 8)
            start = muzzle(of: player, at: distance, along: axes, in: engine)
            var forward = axes.forward
            try fire(bullet, from: player, at: start, along: &forward, in: &engine)
        }
        let first = PlayerFlash.chaingun1.rawValue
        flash(PlayerFlash(rawValue: first &+ UInt8(max(shots - 1, 0))), of: player, in: &engine)
        try makeNoise(.weapon, by: player, at: start, in: &engine)
        useAmmunition(shots, of: player, in: engine)
    }

    /// Shows the next picture of a chaingun, which speeds up, turns while the trigger is down, and slows down.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The picture, or `nil` if the trigger was let go before the chaingun turned fast.
    private mutating func turnChaingun(of player: EntityNumber, in engine: inout some GameEngine) -> UInt8? {
        guard let record = self[player: player], var frame = engine[player: player]?.state.gunFrame else {
            return nil
        }
        if frame == 5 {
            engine.play(SoundRequest(engine.soundIndex(named: "weapons/chngnu1a.wav"), of: player, attenuation: 2))
        }
        let isTriggerDown = record.buttons.contains(.attack)
        if frame == 14, !isTriggerDown {
            engine[player: player]?.state.gunFrame = 32
            self[player: player]?.weaponry.sound = .none
            return nil
        }
        frame = frame == 21 && isTriggerDown && loadedAmmunition(of: player) != 0 ? 15 : frame &+ 1
        engine[player: player]?.state.gunFrame = frame
        if frame == 22 {
            self[player: player]?.weaponry.sound = .none
            engine.play(SoundRequest(engine.soundIndex(named: "weapons/chngnd1a.wav"), of: player, attenuation: 2))
        } else {
            self[player: player]?.weaponry.sound = engine.soundIndex(named: "weapons/chngnl1a.wav")
        }
        return frame
    }
}
