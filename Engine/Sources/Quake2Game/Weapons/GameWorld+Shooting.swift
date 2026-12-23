// SPDX-License-Identifier: GPL-2.0-or-later
// P_ProjectSource, weapon_grenadelauncher_fire, Weapon_RocketLauncher_Fire, Blaster_Fire, weapon_railgun_fire and
// weapon_bfg_fire of id's game/p_weapon.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets a player's weapon do what it does in this picture of firing.
    ///
    /// - Parameters:
    ///   - weapon: The weapon.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fire(
        _ weapon: WeaponKind, by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch weapon {
        case .handGrenade: assertionFailure("a grenade in the hand has pictures of its own")
        case .blaster:
            let damage: Int32 = engine.isDeathmatch ? 15 : 10
            try fireBlaster(by: player, damage: damage, effects: .blaster, in: &engine)
            showNextFrame(of: player, in: &engine)
        case .shotgun: try fireShotgun(by: player, in: &engine)
        case .superShotgun: try fireSuperShotgun(by: player, in: &engine)
        case .machineGun: try fireMachineGun(by: player, in: &engine)
        case .chaingun: try fireChaingun(by: player, in: &engine)
        case .grenadeLauncher: try fireGrenadeLauncher(by: player, in: &engine)
        case .rocketLauncher: try fireRocketLauncher(by: player, in: &engine)
        case .hyperblaster: try fireHyperblaster(by: player, in: &engine)
        case .railgun: try fireRailgun(by: player, in: &engine)
        case .bfg: try fireBFG(by: player, in: &engine)
        case .added(let action):
            let rules = rules
            try rules.fireWeapon(of: player, action, world: &self, engine: &engine)
        }
    }

    // MARK: What all shots need

    /// Returns where a player aims.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - turn: How far the shot is turned from there, in degrees.
    /// - Returns: The directions in front, to the right and above.
    func aim(of player: EntityNumber, turnedBy turn: SIMD3<Float> = .zero) -> AngleAxes {
        AngleAxes(angles: (self[player: player]?.viewAngles ?? .zero) + turn)
    }

    /// Returns how high above a player's place most shots begin.
    ///
    /// - Parameter player: The player.
    /// - Returns: The height, a little below the eyes.
    func eyeHeight(of player: EntityNumber) -> Float {
        Float(self[player].viewHeight - 8)
    }

    /// Returns where a player's shot begins, which depends on the hand that holds the weapon (`P_ProjectSource`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - distance: How far in front, to the right and above the player's place a right-handed player holds it.
    ///   - axes: Where the player aims.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The point.
    func muzzle(
        of player: EntityNumber, at distance: SIMD3<Float>, along axes: AngleAxes, in engine: borrowing some GameEngine
    ) -> SIMD3<Float> {
        var distance = distance
        switch self[player: player]?.belongings.hand {
        case .left: distance.y *= -1
        case .center: distance.y = 0
        case .right, nil: break
        }
        return engine[player].state.origin.projected(by: distance, along: axes)
    }

    /// Takes ammunition from a player, unless the rules make it endless.
    ///
    /// - Parameters:
    ///   - amount: How much.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func useAmmunition(_ amount: Int32, of player: EntityNumber, in engine: borrowing some GameEngine) {
        guard !engine.deathmatchRules.contains(.infiniteAmmunition),
            let ammunition = self[player: player]?.weaponry.ammunition
        else { return }
        self[player: player]?.belongings[ammunition] -= amount
    }

    /// Returns how much ammunition a player has for the weapon in hand.
    ///
    /// - Parameter player: The player.
    /// - Returns: The number, or 0 if the weapon needs none.
    func loadedAmmunition(of player: EntityNumber) -> Int32 {
        guard let record = self[player: player], let ammunition = record.weaponry.ammunition else { return 0 }
        return record.belongings[ammunition]
    }

    /// Shows the next picture of the weapon in a player's hands.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    func showNextFrame(of player: EntityNumber, in engine: inout some GameEngine) {
        engine[player: player]?.state.gunFrame &+= 1
    }

    /// Lets a player's weapon push the view back and up.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - axes: Where the player aims.
    ///   - distance: How far it pushes back.
    ///   - pitch: How far it turns the view up, in degrees.
    mutating func kickView(of player: EntityNumber, along axes: AngleAxes, back distance: Float, up pitch: Float) {
        self[player: player]?.view.kickOrigin = -distance * axes.forward
        self[player: player]?.view.kickAngles.x = -pitch
    }

    /// Shows everyone in sight that a player's weapon flashes, and lets them hear it.
    ///
    /// - Parameters:
    ///   - weapon: The weapon.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    func flash(_ weapon: PlayerFlash, of player: EntityNumber, in engine: inout some GameEngine) {
        let isSilenced = (self[player: player]?.weaponry.silencedShots ?? 0) != 0
        let message = PlayerFlashMessage(entity: player, weapon: weapon, isSilenced: isSilenced)
        let origin = engine[player].state.origin
        engine.send(.playerFlash(message), to: .withinSight(of: origin), isReliable: false)
    }

    // MARK: Shots that fly

    /// Fires a bolt of the blaster or the hyperblaster (`Blaster_Fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - shift: How far from the usual place it begins.
    ///   - damage: How much it hurts without quadruple damage.
    ///   - isHyper: Whether it comes from the hyperblaster.
    ///   - effects: How it shines.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireBlaster(
        by player: EntityNumber, shiftedBy shift: SIMD3<Float> = .zero, damage: Int32, isHyper: Bool = false,
        effects: EntityEffects, in engine: inout some GameEngine
    ) throws(EngineError) {
        let axes = aim(of: player)
        let distance = SIMD3(24, 8, eyeHeight(of: player)) + shift
        let start = muzzle(of: player, at: distance, along: axes, in: engine)
        kickView(of: player, along: axes, back: 2, up: 1)
        var direction = axes.forward
        direction.normalize()
        try fireBolt(
            from: player, at: start, along: direction, damage: hasQuad(player) ? damage * 4 : damage, speed: 1000,
            effects: effects, cause: isHyper ? .hyperblaster : .blaster, in: &engine)
        flash(isHyper ? .hyperblaster : .blaster, of: player, in: &engine)
        try makeNoise(.weapon, by: player, at: start, in: &engine)
    }

    /// Fires the grenade launcher (`weapon_grenadelauncher_fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func fireGrenadeLauncher(
        by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let axes = aim(of: player)
        let start = muzzle(of: player, at: SIMD3(8, 8, eyeHeight(of: player)), along: axes, in: engine)
        kickView(of: player, along: axes, back: 2, up: 1)
        let grenade = Grenade(damage: hasQuad(player) ? 480 : 120, radius: 160, speed: 600, timer: 2.5)
        try fire(grenade, from: player, at: start, along: axes.forward, in: &engine)
        try finishShot(of: player, .grenadeLauncher, at: start, using: 1, in: &engine)
    }

    /// Fires the rocket launcher (`Weapon_RocketLauncher_Fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func fireRocketLauncher(
        by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let damage = 100 + Int32(truncatingLikeX86: Double(random.unitValue()) * 20)
        let factor: Int32 = hasQuad(player) ? 4 : 1
        let axes = aim(of: player)
        kickView(of: player, along: axes, back: 2, up: 1)
        let start = muzzle(of: player, at: SIMD3(8, 8, eyeHeight(of: player)), along: axes, in: engine)
        try fireRocket(
            from: player, at: start, along: axes.forward, damage: damage * factor, speed: 650, radius: 120,
            radiusDamage: 120 * factor, in: &engine)
        try finishShot(of: player, .rocketLauncher, at: start, using: 1, in: &engine)
    }

    /// Fires the railgun (`weapon_railgun_fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func fireRailgun(
        by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let factor: Int32 = hasQuad(player) ? 4 : 1
        // The usual damage would be too much for a deathmatch.
        let damage: Int32 = engine.isDeathmatch ? 100 : 150
        let axes = aim(of: player)
        kickView(of: player, along: axes, back: 3, up: 3)
        let start = muzzle(of: player, at: SIMD3(0, 7, eyeHeight(of: player)), along: axes, in: engine)
        try fireRail(
            from: player, at: start, along: axes.forward, damage: damage * factor, knockback: (damage + 100) * factor,
            in: &engine)
        try finishShot(of: player, .railgun, at: start, using: 1, in: &engine)
    }

    /// Winds up the BFG10K, or fires it (`weapon_bfg_fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func fireBFG(
        by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        if engine[player: player]?.state.gunFrame == 9 {
            flash(.bfg, of: player, in: &engine)
            showNextFrame(of: player, in: &engine)
            try makeNoise(.weapon, by: player, at: engine[player].state.origin, in: &engine)
            return
        }
        // Hits on the power armour can have used up the cells meanwhile.
        guard loadedAmmunition(of: player) >= 50 else { return showNextFrame(of: player, in: &engine) }
        let damage: Int32 = engine.isDeathmatch ? 200 : 500
        let axes = aim(of: player)
        self[player: player]?.view.kickOrigin = -2 * axes.forward
        // The view jumps up and comes down slowly.
        self[player: player]?.view.damagePitch = -40
        let newDamageRoll = Float(random.signedValue() * 8)
        self[player: player]?.view.damageRoll = newDamageRoll
        let newDamageEnd = level.time(after: Self.damageKickTime)
        self[player: player]?.view.damageEnd = newDamageEnd
        let start = muzzle(of: player, at: SIMD3(8, 8, eyeHeight(of: player)), along: axes, in: engine)
        try fireBFG(
            from: player, at: start, along: axes.forward, damage: hasQuad(player) ? damage * 4 : damage, speed: 400,
            radius: 1000, in: &engine)
        showNextFrame(of: player, in: &engine)
        try makeNoise(.weapon, by: player, at: start, in: &engine)
        useAmmunition(50, of: player, in: engine)
    }

    /// Does what follows most shots: the flash, the next picture, the noise, and the ammunition.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - weapon: The weapon that flashes.
    ///   - start: Where the shot began.
    ///   - amount: How much ammunition it used.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func finishShot(
        of player: EntityNumber, _ weapon: PlayerFlash, at start: SIMD3<Float>, using amount: Int32,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        flash(weapon, of: player, in: &engine)
        showNextFrame(of: player, in: &engine)
        try makeNoise(.weapon, by: player, at: start, in: &engine)
        useAmmunition(amount, of: player, in: engine)
    }
}
