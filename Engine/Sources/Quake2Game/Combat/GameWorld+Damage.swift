// SPDX-License-Identifier: GPL-2.0-or-later
// T_Damage, Killed and SpawnDamage of id's game/g_combat.c.
import Quake2Foundation
public import Quake2Networking

/// One hit: who hits, from where and how hard (the arguments of `T_Damage`).
///
/// ```swift
/// let blow = Hit(from: door, at: engine[player].state.origin, damage: 2, knockback: 1, cause: .crush)
/// try world.hurt(player, by: blow, in: &engine)
/// ```
public struct Hit: Sendable {
    /// What hits, such as a rocket (`inflictor`).
    public var inflictor: EntityNumber

    /// Who is to blame, such as the player who fired it; or `nil` if no one is known (`attacker`).
    public var attacker: EntityNumber?

    /// The direction of the hit, which needn't have the length 1 (`dir`).
    public var direction: SIMD3<Float>

    /// Where it hits (`point`).
    public var point: SIMD3<Float>

    /// The direction in which the surface that is hit faces (`normal`).
    public var normal: SIMD3<Float>

    /// How much health it costs.
    public var damage: Int32

    /// How hard it pushes.
    public var knockback: Int32

    /// How it works.
    public var options: HitOptions

    /// What the message about a death says (`mod`).
    public var cause: CauseOfDeath

    /// Creates a hit for which the entity that hits is to blame.
    ///
    /// - Parameters:
    ///   - number: What hits, and who is to blame.
    ///   - point: Where it hits.
    ///   - direction: The direction of the hit.
    ///   - normal: The direction in which the surface that is hit faces.
    ///   - damage: How much health it costs.
    ///   - knockback: How hard it pushes.
    ///   - options: How it works.
    ///   - cause: What the message about a death says.
    public init(
        from number: EntityNumber, at point: SIMD3<Float>, along direction: SIMD3<Float> = .zero,
        normal: SIMD3<Float> = .zero, damage: Int32, knockback: Int32 = 0, options: HitOptions = [],
        cause: CauseOfDeath
    ) {
        inflictor = number
        attacker = number
        self.direction = direction
        self.point = point
        self.normal = normal
        self.damage = damage
        self.knockback = knockback
        self.options = options
        self.cause = cause
    }
}

extension GameWorld {
    /// Hurts an entity (`T_Damage`).
    ///
    /// - Parameters:
    ///   - target: The entity.
    ///   - hit: The hit.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func hurt(
        _ target: EntityNumber, by hit: Hit, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard self[target].vulnerability != .none else { return }
        var hit = hit
        protectTeam(of: target, from: &hit, in: engine)
        causeOfDeath = hit.cause
        hit.direction.normalize()
        adjustDamage(of: &hit, to: target, in: engine)
        if self[target].flags.contains(.ignoresKnockback) { hit.knockback = 0 }
        knockBack(target, by: hit, in: engine)
        let isPlayer = isPlayer(target)
        let isMonster = engine[target].flags.contains(.monster)
        let sparks: TemporaryEntity.Kind = hit.options.contains(.isBullet) ? .bulletSparks : .sparks
        var harm = FrameHarm()
        var damage = hit.damage
        if isProtected(target, from: hit, sparks: sparks, in: &engine) {
            harm.armor = hit.damage
            damage = 0
        }
        harm.powerArmor = usePowerArmor(of: target, against: hit, damage: damage, in: &engine)
        damage -= harm.powerArmor
        let armor = useArmor(of: target, against: hit, damage: damage, sparks: sparks, in: &engine)
        damage -= armor
        harm.armor += armor
        if damage != 0 {
            showHit(isMonster || isPlayer ? .blood : sparks, at: hit.point, normal: hit.normal, in: &engine)
            self[target].health &-= damage
            if self[target].health <= 0 {
                if isMonster || isPlayer { self[target].flags.insert(.ignoresKnockback) }
                try kill(target, by: hit, damage: damage, in: &engine)
                return
            }
        }
        if isMonster {
            try provoke(target, by: hit, damage: damage, in: &engine)
        } else if damage != 0, let action = self[target].pain,
            !(isPlayer && self[target].flags.contains(.godMode))
        {
            try feelPain(target, by: hit, damage: damage, action, in: &engine)
        }
        harm.blood = damage
        harm.knockback = hit.knockback
        self[player: target]?.harm.add(harm, from: hit.point)
    }

    /// Marks a hit by someone of the same team, or takes its damage away if the rules say so.
    ///
    /// - Parameters:
    ///   - target: Whom it hits.
    ///   - hit: The hit.
    ///   - engine: What the game can ask of the server.
    private func protectTeam(of target: EntityNumber, from hit: inout Hit, in engine: borrowing some GameEngine) {
        let rules = engine.deathmatchRules
        let modes = [engine.isDeathmatch, engine.isCooperative]
        guard let attacker = hit.attacker, attacker != target, modes.contains(true),
            areInSameTeam(target, attacker, by: rules)
        else { return }
        if rules.contains(.noFriendlyFire) { hit.damage = 0 } else { hit.cause.isFriendlyFire = true }
    }

    /// Changes the damage by the rules of the game: half for players of an easy game, twice for surprised monsters.
    ///
    /// - Parameters:
    ///   - hit: The hit.
    ///   - target: Whom it hits.
    ///   - engine: What the game can ask of the server.
    private func adjustDamage(of hit: inout Hit, to target: EntityNumber, in engine: borrowing some GameEngine) {
        if engine.value(of: "skill") == 0, !engine.isDeathmatch, isPlayer(target) {
            hit.damage /= 2
            if hit.damage == 0 { hit.damage = 1 }
        }
        let isFromPlayer = hit.attacker.map { isPlayer($0) } ?? false
        if !hit.options.contains(.isIndirect), engine[target].flags.contains(.monster), isFromPlayer,
            engine.entity(self[target].enemy) == nil, self[target].health > 0
        {
            hit.damage &*= 2
        }
    }

    /// Pushes an entity that was hit, if it can be pushed.
    ///
    /// - Parameters:
    ///   - target: The entity.
    ///   - hit: The hit, whose direction has the length 1.
    ///   - engine: What the game can ask of the server.
    private mutating func knockBack(_ target: EntityNumber, by hit: Hit, in engine: borrowing some GameEngine) {
        guard !hit.options.contains(.hasNoKnockback), hit.knockback != 0 else { return }
        switch self[target].movement {
        case .none, .bounce, .push, .stop: return
        case .noClip, .walk, .step, .fly, .toss, .flyMissile: break
        }
        let mass = Double(max(self[target].mass, 50))
        // Players who hit themselves fly further, which makes rocket jumps possible.
        let strength = isPlayer(target) && hit.attacker == target ? 1600.0 : 500.0
        self[target].velocity += Float(strength * Double(hit.knockback) / mass) * hit.direction
    }

    /// Returns whether a cheat or a power-up keeps a hit from an entity.
    ///
    /// - Parameters:
    ///   - target: The entity.
    ///   - hit: The hit.
    ///   - sparks: What the hit looks like.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the hit costs no health.
    private mutating func isProtected(
        _ target: EntityNumber, from hit: Hit, sparks: TemporaryEntity.Kind, in engine: inout some GameEngine
    ) -> Bool {
        guard !hit.options.contains(.ignoresProtection) else { return false }
        let hasGodMode = self[target].flags.contains(.godMode)
        if hasGodMode { showHit(sparks, at: hit.point, normal: hit.normal, in: &engine) }
        guard let end = self[player: target]?.invulnerabilityEnd, end > Float(level.frameNumber) else {
            return hasGodMode
        }
        if self[target].nextPain < level.time {
            engine.play("items/protect4.wav", of: target, on: .item)
            self[target].nextPain = level.time + 2
        }
        return true
    }

    /// Lets an entity die (`Killed`).
    ///
    /// - Parameters:
    ///   - target: The entity.
    ///   - hit: The hit that killed it.
    ///   - damage: How much health the hit cost.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func kill(
        _ target: EntityNumber, by hit: Hit, damage: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[target].health = max(self[target].health, -999)
        self[target].enemy = hit.attacker.map { engine.reference(to: $0) }
        let isLivingMonster = engine[target].flags.contains(.monster) && self[target].life != .dead
        if isLivingMonster, !self[target].monster.flags.contains(.isFriend) {
            level.killedMonsterCount += 1
            if engine.isCooperative, let attacker = hit.attacker { self[player: attacker]?.visit.score += 1 }
            // A medic doesn't revive the monsters that it has killed itself.
            if let attacker = hit.attacker, self[attacker].className == "monster_medic" {
                engine[target].owner = engine.reference(to: attacker)
            }
        }
        if isLivingMonster, ![.push, .stop, .none].contains(self[target].movement) {
            self[target].touch = nil
            try leaveBehind(by: target, in: &engine)
        }
        // id's code called a function that wasn't there if something without an end was killed.
        guard let action = self[target].death else { return }
        try die(target, by: hit, damage: damage, action, in: &engine)
    }

    /// Shows what a hit looks like (`SpawnDamage`).
    ///
    /// - Parameters:
    ///   - kind: Blood or sparks.
    ///   - point: Where it hit.
    ///   - normal: The direction in which the surface faces.
    ///   - engine: What the game can ask of the server.
    func showHit(
        _ kind: TemporaryEntity.Kind, at point: SIMD3<Float>, normal: SIMD3<Float>, in engine: inout some GameEngine
    ) {
        var effect = TemporaryEntity(kind)
        effect.position = point
        effect.direction = normal
        engine.send(.temporaryEntity(effect), to: .withinSight(of: point), isReliable: false)
    }
}

extension FrameHarm {
    /// Adds what one hit did.
    ///
    /// - Parameters:
    ///   - other: What it did.
    ///   - point: Where it hit.
    mutating func add(_ other: FrameHarm, from point: SIMD3<Float>) {
        powerArmor &+= other.powerArmor
        armor &+= other.armor
        blood &+= other.blood
        knockback &+= other.knockback
        source = point
    }
}
