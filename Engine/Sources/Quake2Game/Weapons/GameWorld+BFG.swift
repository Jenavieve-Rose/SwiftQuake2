// SPDX-License-Identifier: GPL-2.0-or-later
// fire_bfg, bfg_think, bfg_touch and bfg_explode of id's game/g_weapon.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Fires the ball of the BFG10K (`fire_bfg`).
    ///
    /// - Parameters:
    ///   - number: Who fires it.
    ///   - start: Where it begins.
    ///   - direction: Where it flies, with the length 1.
    ///   - damage: How much its flash hurts in its middle.
    ///   - speed: How fast it flies.
    ///   - radius: How far its flash reaches.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireBFG(
        from number: EntityNumber, at start: SIMD3<Float>, along direction: SIMD3<Float>, damage: Int32,
        speed: Int32, radius: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        let ball = try spawn(in: &engine)
        engine[ball].state.origin = start
        self[ball].moveDirection = direction
        engine[ball].state.angles = direction.directionAngles
        self[ball].velocity = Float(speed) * direction
        prepareShot(ball, of: number, .flyMissile, in: &engine)
        engine[ball].state.effects.formUnion([.bfg, .animatesAllFast])
        engine[ball].state.model = engine.modelIndex(named: "sprites/s_bfg1.sp2")
        self[ball].touch = .bfg
        self[ball].radiusDamage = damage
        self[ball].damageRadius = radius
        self[ball].className = "bfg blast"
        engine[ball].state.sound = engine.soundIndex(named: "weapons/bfg__l1a.wav")
        self[ball].teamLeader = engine.reference(to: ball)
        planNextFrame(.bfgBurn, for: ball)
        try letMonsterDodge(shotOf: number, from: start, along: direction, speed: speed, in: &engine)
        engine.link(ball)
    }

    /// Lets the ball of the BFG10K send its beams to everything alive around it (`bfg_think`).
    ///
    /// - Parameters:
    ///   - number: The ball.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func burnWithBFG(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let owner = engine.entity(engine[number].owner)
        let origin = engine[number].state.origin
        var previous: EntityNumber?
        while let target = entity(near: origin, within: 256, after: previous, in: engine) {
            previous = target
            guard target != number, target != owner, self[target].vulnerability != .none,
                lives(target, in: engine) || self[target].className == "misc_explobox"
            else { continue }
            var direction = engine[target].absoluteBox.minimum + 0.5 * engine[target].size - origin
            direction.normalize()
            var beam = TemporaryEntity(.bfgLaser)
            beam.position = origin
            beam.end = try burn(along: direction, from: number, of: owner, in: &engine)
            engine.send(.temporaryEntity(beam), to: .withinHearing(of: origin), isReliable: false)
        }
        self[number].nextThink = level.time(after: LevelState.frameTime)
    }

    /// Returns whether an entity is a player or a monster.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it is.
    private func lives(_ number: EntityNumber, in engine: borrowing some GameEngine) -> Bool {
        engine[number].flags.contains(.monster) || isPlayer(number)
    }

    /// Lets one beam of the BFG10K burn everything on its way to a wall.
    ///
    /// - Parameters:
    ///   - way: Where the beam goes.
    ///   - number: The ball.
    ///   - owner: Who fired it, who isn't hurt; or `nil`.
    ///   - engine: What the game can ask of the server.
    /// - Returns: Where the beam ends.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func burn(
        along way: SIMD3<Float>, from number: EntityNumber, of owner: EntityNumber?,
        in engine: inout some GameEngine
    ) throws(EngineError) -> SIMD3<Float> {
        var start = engine[number].state.origin
        let end = start + 2048 * way
        var direction = way
        var ignored = number
        var passed: Set<EntityNumber> = []
        while true {
            let hit = Self.trace(from: start, to: end, passing: ignored, [.solid, .monster, .deadMonster], in: &engine)
            let target = hit.entity ?? .world
            // Two things in the same place would take turns to stop the beam for ever.
            guard passed.insert(target).inserted else { return hit.trace.end }
            if self[target].vulnerability != .none, !self[target].flags.contains(.ignoresLasers), target != owner {
                var blow = Hit(
                    from: number, at: hit.trace.end, along: direction, damage: engine.isDeathmatch ? 5 : 10,
                    knockback: 1, options: .isEnergy, cause: .bfgLaser)
                blow.attacker = owner
                try hurt(target, by: blow, in: &engine)
                // id's code gives the direction of each hit the length 1 once more, which changes its last bits.
                direction.normalize()
            }
            guard lives(target, in: engine) else {
                var sparks = TemporaryEntity(.laserSparks)
                sparks.count = 4
                sparks.position = hit.trace.end
                sparks.direction = hit.trace.normal
                sparks.color = UInt8(truncatingIfNeeded: engine[number].state.skin)
                engine.send(.temporaryEntity(sparks), to: .withinSight(of: hit.trace.end), isReliable: false)
                return hit.trace.end
            }
            ignored = target
            start = hit.trace.end
        }
    }

    /// Lets the ball of the BFG10K burst at what it meets (`bfg_touch`).
    ///
    /// - Parameters:
    ///   - number: The ball.
    ///   - other: What it meets.
    ///   - contact: Where it meets it, or `nil`.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchBFG(
        _ number: EntityNumber, by other: EntityNumber, contact: Contact?, in engine: inout some GameEngine
    ) throws(EngineError) {
        let owner = engine.entity(engine[number].owner)
        guard other != owner else { return }
        if contact?.surface.flags.contains(.sky) == true {
            free(number, in: &engine)
            return
        }
        let origin = engine[number].state.origin
        if let owner { try makeNoise(.impact, by: owner, at: origin, in: &engine) }
        if self[other].vulnerability != .none {
            var hit = Hit(
                from: number, at: origin, along: self[number].velocity, normal: contact?.normal ?? .zero,
                damage: 200, cause: .bfgBlast)
            hit.attacker = owner
            try hurt(other, by: hit, in: &engine)
            // The hit takes the speed as its direction and gives it the length 1, so the ball hardly goes back below.
            self[number].velocity.normalize()
        }
        try explode(
            number, attacker: owner, damage: 200, ignoring: other, radius: 100, cause: .bfgBlast, in: &engine)
        engine.play("weapons/bfg__x1b.wav", of: number, on: .voice)
        engine[number].solidity = .none
        self[number].touch = nil
        engine[number].state.origin += Float(-LevelState.frameTime) * self[number].velocity
        self[number].velocity = .zero
        engine[number].state.model = engine.modelIndex(named: "sprites/s_bfg3.sp2")
        engine[number].state.frame = 0
        engine[number].state.sound = .none
        engine[number].state.effects.remove(.animatesAllFast)
        planNextFrame(.bfgFlash, for: number)
        self[number].enemy = engine.reference(to: other)
        let place = engine[number].state.origin
        var effect = TemporaryEntity(.bfgBigExplosion)
        effect.position = place
        engine.send(.temporaryEntity(effect), to: .withinSight(of: place), isReliable: false)
    }

    /// Shows the next picture of the burst, whose first one hurts all whom the shooter can see (`bfg_explode`).
    ///
    /// - Parameters:
    ///   - number: The ball.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func flashBFG(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if engine[number].state.frame == 0 { try hurtInSightOfBFG(number, in: &engine) }
        self[number].nextThink = level.time(after: LevelState.frameTime)
        engine[number].state.frame &+= 1
        if engine[number].state.frame == 5 { self[number].think = .free }
    }

    /// Hurts everything that both the burst and the shooter can reach.
    ///
    /// - Parameters:
    ///   - number: The ball.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func hurtInSightOfBFG(
        _ number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let owner = engine.entity(engine[number].owner)
        let radius = self[number].damageRadius
        var previous: EntityNumber?
        while let target = entity(near: engine[number].state.origin, within: radius, after: previous, in: engine) {
            previous = target
            guard self[target].vulnerability != .none, target != owner, canReach(target, from: number, in: &engine)
            else { continue }
            if let owner { guard canReach(target, from: owner, in: &engine) else { continue } }
            let box = engine[target].box
            let place = engine[target].state.origin
            let away = engine[number].state.origin - (place + 0.5 * (box.minimum + box.maximum))
            let share = 1 - Double(away.length / radius).squareRoot()
            let points = Float(Double(self[number].radiusDamage) * share)
            showExplosion(.bfgExplosion, at: place, heardFrom: place, in: &engine)
            var hit = Hit(
                from: number, at: place, along: self[number].velocity,
                damage: Int32(truncatingLikeX86: Double(points)), options: .isEnergy, cause: .bfgEffect)
            hit.attacker = owner
            try hurt(target, by: hit, in: &engine)
        }
    }
}
