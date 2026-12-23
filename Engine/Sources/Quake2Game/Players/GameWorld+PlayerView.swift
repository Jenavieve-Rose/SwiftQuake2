// SPDX-License-Identifier: GPL-2.0-or-later
// P_DamageFeedback, SV_CalcViewOffset, SV_CalcGunOffset, SV_AddBlend and SV_CalcBlend of id's game/p_view.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// How many seconds a hit shakes the view (`DAMAGE_TIME`).
    static let damageKickTime = 0.5

    /// How many seconds a fall lowers the view (`FALL_TIME`).
    static let fallKickTime = 0.3

    // MARK: Hits

    /// Shows a player what hits have done in this frame: a colour, a jolt, a cry and a movement of the body
    /// (`P_DamageFeedback`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - axes: Where the player looks.
    ///   - engine: What the game can ask of the server.
    mutating func showHarm(to player: EntityNumber, axes: AngleAxes, in engine: inout some GameEngine) {
        guard var record = self[player: player] else { return }
        let harm = record.harm
        let isVulnerable =
            !self[player].flags.contains(.godMode) && record.invulnerabilityEnd <= Float(level.frameNumber)
        let flashes: Int16 = (harm.blood != 0 ? 1 : 0) | (harm.armor != 0 && isVulnerable ? 2 : 0)
        engine[player: player]?.state.statistics[PlayerStatistic.flashes] = flashes
        let total = Float(harm.blood &+ harm.armor &+ harm.powerArmor)
        guard total != 0 else { return }
        startPainAnimation(of: player, in: &engine)
        let count = max(total, 10)
        if level.time > self[player].nextPain, isVulnerable {
            let variant = 1 + (random.next() & 1)
            self[player].nextPain = level.time(after: 0.7)
            let health = self[player].health
            let loudness = health < 25 ? 25 : health < 50 ? 50 : health < 75 ? 75 : 100
            engine.play("*pain\(loudness)_\(variant).wav", of: player, on: .voice)
        }
        record = self[player: player] ?? record
        let alpha = Double(Float(Double(max(record.view.damageAlpha, 0)) + Double(count) * 0.01))
        record.view.damageAlpha = Float(alpha < 0.2 ? 0.2 : alpha > 0.6 ? 0.6 : alpha)
        var color = SIMD3<Float>.zero
        if harm.powerArmor != 0 { color += Float(harm.powerArmor) / total * SIMD3(0, 1, 0) }
        if harm.armor != 0 { color += Float(harm.armor) / total * SIMD3(1, 1, 1) }
        if harm.blood != 0 { color += Float(harm.blood) / total * SIMD3(1, 0, 0) }
        record.view.damageColor = color
        let push = Float(harm.knockback.magnitude)
        if push != 0, self[player].health > 0 {
            var kick = push * 100 / Float(self[player].health)
            if Double(kick) < Double(count) * 0.5 { kick = Float(Double(count) * 0.5) }
            kick = min(kick, 50)
            var direction = harm.source - engine[player].state.origin
            direction.normalize()
            record.view.damageRoll = Float(Double(kick * direction.dot(axes.right)) * 0.3)
            record.view.damagePitch = Float(Double(kick * -direction.dot(axes.forward)) * 0.3)
            record.view.damageEnd = level.time(after: Self.damageKickTime)
        }
        record.harm.blood = 0
        record.harm.armor = 0
        record.harm.powerArmor = 0
        record.harm.knockback = 0
        self[player: player] = record
    }

    /// Shows the body of a player who was hit, in one of three ways by turns.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func startPainAnimation(of player: EntityNumber, in engine: inout some GameEngine) {
        guard let priority = self[player: player]?.animation.priority, priority < .pain,
            engine[player].state.model == Self.playerModel
        else { return }
        var frames = PlayerFrames.duckedPain
        if !isDucking(player, in: engine) {
            painCount = (painCount + 1) % PlayerFrames.pains.count
            frames = PlayerFrames.pains[painCount]
        }
        startAnimation(from: frames.lowerBound - 1, to: frames.upperBound, .pain, of: player, in: &engine)
    }

    // MARK: Where the eyes and the weapon are

    /// Works out where a player's eyes are and how they are turned (`SV_CalcViewOffset`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - stride: How the player walks.
    ///   - engine: What the game can ask of the server.
    mutating func moveView(of player: EntityNumber, _ stride: PlayerStride, in engine: inout some GameEngine) {
        guard let record = self[player: player] else { return }
        let fall = max(0, Float(Double(record.view.fallEnd - level.time) / Self.fallKickTime))
        if self[player].life != .alive {
            engine[player: player]?.state.kickAngles = .zero
            engine[player: player]?.state.viewAngles = SIMD3(-15, record.killerYaw, 40)
        } else {
            let angles = kickAngles(of: player, stride, fall: fall, in: engine)
            engine[player: player]?.state.kickAngles = angles
        }
        var offset = SIMD3(0, 0, Float(self[player].viewHeight))
        offset.z = Float(Double(offset.z) - Double(fall * record.view.fallDepth) * 0.4)
        offset.z += min(stride.lift * stride.speed * engine.value(of: "bob_up"), 6)
        offset += record.view.kickOrigin
        // The eyes must stay inside of the player's box.
        offset.x = min(max(offset.x, -14), 14)
        offset.y = min(max(offset.y, -14), 14)
        offset.z = min(max(offset.z, -22), 30)
        engine[player: player]?.state.viewOffset = offset
    }

    /// Returns how far shots, hits, falls and walking turn a player's view.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - stride: How the player walks.
    ///   - fall: How much of the last fall is still to be seen, from 0 to 1.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The angles.
    private mutating func kickAngles(
        of player: EntityNumber, _ stride: PlayerStride, fall: Float, in engine: borrowing some GameEngine
    ) -> SIMD3<Float> {
        guard var view = self[player: player]?.view else { return .zero }
        var angles = view.kickAngles
        var ratio = Float(Double(view.damageEnd - level.time) / Self.damageKickTime)
        if ratio < 0 {
            ratio = 0
            view.damagePitch = 0
            view.damageRoll = 0
            self[player: player]?.view = view
        }
        angles.x += ratio * view.damagePitch
        angles.z += ratio * view.damageRoll
        angles.x += fall * view.fallDepth
        let velocity = self[player].velocity
        angles.x += velocity.dot(stride.axes.forward) * engine.value(of: "run_pitch")
        angles.z += velocity.dot(stride.axes.right) * engine.value(of: "run_roll")
        let strength: Float = isDucking(player, in: engine) ? 6 : 1
        angles.x += stride.lift * engine.value(of: "bob_pitch") * stride.speed * strength
        let sway = stride.lift * engine.value(of: "bob_roll") * stride.speed * strength
        angles.z += stride.cycle & 1 != 0 ? -sway : sway
        return angles
    }

    /// Works out how the weapon in a player's hands sways and lags behind the view (`SV_CalcGunOffset`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - stride: How the player walks.
    ///   - engine: What the game can ask of the server.
    func moveGun(of player: EntityNumber, _ stride: PlayerStride, in engine: inout some GameEngine) {
        guard let old = self[player: player]?.view.oldAngles, let new = engine[player: player]?.state.viewAngles
        else { return }
        let sway = Double(stride.speed * stride.lift)
        let sign: Float = stride.cycle & 1 != 0 ? -1 : 1
        var angles = SIMD3(Float(sway * 0.005), sign * Float(sway * 0.01), sign * Float(sway * 0.005))
        for axis in 0..<3 {
            var delta = old[axis] - new[axis]
            if delta > 180 { delta -= 360 }
            if delta < -180 { delta += 360 }
            delta = min(max(delta, -45), 45)
            if axis == 1 { angles.z = Float(Double(angles.z) + 0.1 * Double(delta)) }
            angles[axis] = Float(Double(angles[axis]) + 0.2 * Double(delta))
        }
        engine[player: player]?.state.gunAngles = angles
        // These variables are for the makers of weapons.
        var offset = SIMD3<Float>.zero
        offset += stride.axes.forward * engine.value(of: "gun_y")
        offset += stride.axes.right * engine.value(of: "gun_x")
        offset += stride.axes.up * -engine.value(of: "gun_z")
        engine[player: player]?.state.gunOffset = offset
    }

    // MARK: Colour

    /// Colours a player's whole view: in liquids, for power-ups, hits and things picked up (`SV_CalcBlend`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func colorView(of player: EntityNumber, in engine: inout some GameEngine) {
        guard let offset = engine[player: player]?.state.viewOffset, var record = self[player: player] else { return }
        var blend = SIMD4<Float>.zero
        let contents = engine.contents(at: engine[player].state.origin + offset)
        if contents.isDisjoint(with: .waterMask) {
            engine[player: player]?.state.viewFlags.remove(.underWater)
        } else {
            engine[player: player]?.state.viewFlags.insert(.underWater)
        }
        if !contents.isDisjoint(with: [.solid, .lava]) {
            blend.add(SIMD3(1, 0.3, 0), 0.6)
        } else if contents.contains(.slime) {
            blend.add(SIMD3(0, 0.1, 0.05), 0.6)
        } else if contents.contains(.water) {
            blend.add(SIMD3(0.5, 0.3, 0.2), 0.4)
        }
        if let glow = powerUpGlow(of: player, record, in: &engine) { blend.add(glow.color, glow.alpha) }
        blend.add(record.view.damageColor, record.view.damageAlpha)
        blend.add(SIMD3(0.85, 0.7, 0.3), record.pickUpFlash)
        engine[player: player]?.state.blend = blend
        record.view.damageAlpha = max(Float(Double(record.view.damageAlpha) - 0.06), 0)
        record.pickUpFlash = max(Float(Double(record.pickUpFlash) - 0.1), 0)
        self[player: player] = record
    }

    /// Returns the colour of the first power-up that works, which blinks before it ends.
    ///
    /// - Parameters:
    ///   - player: The player, who hears when it begins to blink.
    ///   - record: What the game keeps of the player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The colour and how strong it is, or `nil`.
    private func powerUpGlow(
        of player: EntityNumber, _ record: PlayerRecord, in engine: inout some GameEngine
    ) -> (color: SIMD3<Float>, alpha: Float)? {
        let powerUps: [(end: Float, sound: String, color: SIMD3<Float>, alpha: Float)] = [
            (record.quadEnd, "items/damage2.wav", SIMD3(0, 0, 1), 0.08),
            (record.invulnerabilityEnd, "items/protect2.wav", SIMD3(1, 1, 0), 0.08),
            (record.environmentSuitEnd, "items/airout.wav", SIMD3(0, 1, 0), 0.08),
            (record.breatherEnd, "items/airout.wav", SIMD3(0.4, 1, 0.4), 0.04),
        ]
        let now = Float(level.frameNumber)
        guard let powerUp = powerUps.first(where: { $0.end > now }) else { return nil }
        let remaining = Int32(truncatingLikeX86: Double(powerUp.end - now))
        if remaining == 30 { engine.play(powerUp.sound, of: player, on: .item) }
        return isPowerUpShown(remaining) ? (powerUp.color, powerUp.alpha) : nil
    }

    /// Returns whether a power-up is shown in this frame: always at first, and by turns in its last three seconds.
    ///
    /// - Parameter remaining: How many frames it still works.
    /// - Returns: `true` if it is shown.
    func isPowerUpShown(_ remaining: Int32) -> Bool {
        remaining > 30 || remaining & 4 != 0
    }
}

extension SIMD4<Float> {
    /// Lays a colour over the one that is there (`SV_AddBlend`).
    ///
    /// The first three numbers are the colour, and the fourth how much of it there is.
    ///
    /// - Parameters:
    ///   - color: Red, green and blue, from 0 to 1.
    ///   - alpha: How much of it there is. Nothing happens for 0 or less.
    fileprivate mutating func add(_ color: SIMD3<Float>, _ alpha: Float) {
        guard alpha > 0 else { return }
        let total = w + (1 - w) * alpha
        let share = w / total
        x = x * share + color.x * (1 - share)
        y = y * share + color.y * (1 - share)
        z = z * share + color.z * (1 - share)
        w = total
    }
}
