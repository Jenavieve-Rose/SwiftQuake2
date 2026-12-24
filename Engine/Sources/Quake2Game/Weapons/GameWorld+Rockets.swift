// SPDX-License-Identifier: GPL-2.0-or-later
// fire_rocket, rocket_touch and fire_rail of id's game/g_weapon.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Fires a rocket (`fire_rocket`).
    ///
    /// - Parameters:
    ///   - number: Who fires it.
    ///   - start: Where it begins.
    ///   - direction: Where it flies, with the length 1.
    ///   - damage: How much it hurts what it hits.
    ///   - speed: How fast it flies.
    ///   - radius: How far its explosion reaches.
    ///   - radiusDamage: How much its explosion hurts in its middle.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireRocket(
        from number: EntityNumber, at start: SIMD3<Float>, along direction: SIMD3<Float>, damage: Int32,
        speed: Int32, radius: Float, radiusDamage: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        let rocket = try spawn(in: &engine)
        engine[rocket].state.origin = start
        self[rocket].moveDirection = direction
        engine[rocket].state.angles = direction.directionAngles
        self[rocket].velocity = Float(speed) * direction
        prepareShot(rocket, of: number, .flyMissile, in: &engine)
        engine[rocket].state.effects.insert(.rocket)
        engine[rocket].state.model = engine.modelIndex(named: "models/objects/rocket/tris.md2")
        self[rocket].touch = .rocket
        self[rocket].nextThink = level.time + Float(8000 / speed)
        self[rocket].think = .free
        self[rocket].damage = damage
        self[rocket].radiusDamage = radiusDamage
        self[rocket].damageRadius = radius
        engine[rocket].state.sound = engine.soundIndex(named: "weapons/rockfly.wav")
        self[rocket].className = "rocket"
        try letMonsterDodge(shotOf: number, from: start, along: direction, speed: speed, in: &engine)
        engine.link(rocket)
    }

    /// Lets a rocket explode at what it meets (`rocket_touch`).
    ///
    /// - Parameters:
    ///   - number: The rocket.
    ///   - other: What it meets.
    ///   - contact: Where it meets it, or `nil`.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchRocket(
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
        let place = origin + -0.02 * self[number].velocity
        if self[other].vulnerability != .none {
            var hit = Hit(
                from: number, at: origin, along: self[number].velocity, normal: contact?.normal ?? .zero,
                damage: self[number].damage, cause: .rocket)
            hit.attacker = owner
            try hurt(other, by: hit, in: &engine)
        } else if !engine.isDeathmatch, !engine.isCooperative, let surface = contact?.surface,
            surface.flags.isDisjoint(with: [.warp, .translucent33, .translucent66, .flowing])
        {
            for _ in 0..<(random.next() % 5) {
                try throwDebris(from: number, "models/objects/debris2/tris.md2", speed: 2, at: origin, in: &engine)
            }
        }
        try explode(
            number, attacker: owner, damage: Float(self[number].radiusDamage), ignoring: other,
            radius: self[number].damageRadius, cause: .rocketSplash, in: &engine)
        let isInLiquid = self[number].liquidDepth != 0
        showExplosion(
            isInLiquid ? .rocketExplosionInWater : .rocketExplosion, at: place,
            heardFrom: engine[number].state.origin, in: &engine)
        free(number, in: &engine)
    }

    /// Fires the railgun, whose shot goes through everything that lives (`fire_rail`).
    ///
    /// - Parameters:
    ///   - number: Who fires it.
    ///   - start: Where the shot begins.
    ///   - direction: Where it flies, with the length 1.
    ///   - damage: How much it hurts.
    ///   - knockback: How hard it pushes.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireRail(
        from number: EntityNumber, at start: SIMD3<Float>, along direction: SIMD3<Float>, damage: Int32,
        knockback: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        let end = start + Bullet.range * direction
        var direction = direction
        var from = start
        var ignored: EntityNumber? = number
        var mask: Contents = [.shotMask, .slime, .lava]
        var passed: Set<EntityNumber> = []
        while ignored != nil {
            let hit = Self.trace(from: from, to: end, passing: ignored, mask, in: &engine)
            from = hit.trace.end
            if !hit.trace.contents.isDisjoint(with: [.slime, .lava]) {
                mask.subtract([.slime, .lava])
                continue
            }
            let target = hit.entity ?? .world
            // Two things in the same place would take turns to stop the shot for ever.
            guard passed.insert(target).inserted else { break }
            let lives = engine[target].flags.contains(.monster) || isPlayer(target)
            ignored = lives || engine[target].solidity == .box ? target : nil
            if target != number, self[target].vulnerability != .none {
                let blow = Hit(
                    from: number, at: hit.trace.end, along: direction, normal: hit.trace.normal, damage: damage,
                    knockback: knockback, cause: .railgun)
                try hurt(target, by: blow, in: &engine)
                direction.normalize()
            }
        }
        var trail = TemporaryEntity(.railTrail)
        trail.position = start
        trail.end = from
        let origin = engine[number].state.origin
        engine.send(.temporaryEntity(trail), to: .withinHearing(of: origin), isReliable: false)
        if !mask.contains(.slime) {
            engine.send(.temporaryEntity(trail), to: .withinHearing(of: from), isReliable: false)
        }
        try makeNoise(.impact, by: number, at: from, in: &engine)
    }
}
