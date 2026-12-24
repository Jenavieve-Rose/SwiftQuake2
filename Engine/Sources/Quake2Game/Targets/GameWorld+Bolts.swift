// SPDX-License-Identifier: GPL-2.0-or-later
// target_blaster of id's game/g_target.c, and fire_blaster and blaster_touch of g_weapon.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Blaster bolts

    /// Makes an entity that fires blaster bolts (`SP_target_blaster`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnBlaster(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].use = .blaster
        self[number].moveDirection = engine[number].state.angles.moveDirection
        engine[number].state.angles = .zero
        self[number].noise = engine.soundIndex(named: "weapons/laser2.wav")
        if self[number].damage == 0 { self[number].damage = 15 }
        if self[number].speed == 0 { self[number].speed = 1000 }
        engine[number].flags = .hidden
    }

    /// Fires a bolt (`use_target_blaster`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useBlaster(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].moveDirection.normalize()
        let flags = self[number].spawnFlags
        let effects: EntityEffects = flags & 2 != 0 ? [] : flags & 1 != 0 ? .hyperblaster : .blaster
        try fireBolt(
            from: number, at: engine[number].state.origin, along: self[number].moveDirection,
            damage: self[number].damage, speed: Int32(truncatingLikeX86: Double(self[number].speed)),
            effects: effects, cause: .mapBlaster, in: &engine)
        engine.play(SoundRequest(self[number].noise, of: number, on: .voice))
    }

    /// Fires a blaster bolt (`fire_blaster`).
    ///
    /// - Parameters:
    ///   - number: Who fires it.
    ///   - start: Where it begins.
    ///   - direction: Where it flies, with the length 1.
    ///   - damage: How much it hurts.
    ///   - speed: How fast it flies.
    ///   - effects: How it shines.
    ///   - cause: Which kind of blaster it is, for the message about a death.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireBolt(
        from number: EntityNumber, at start: SIMD3<Float>, along direction: SIMD3<Float>, damage: Int32,
        speed: Int32, effects: EntityEffects, cause: CauseOfDeath, in engine: inout some GameEngine
    ) throws(EngineError) {
        let bolt = try spawn(in: &engine)
        // As a dead monster it doesn't stop the players whose machines predict their moves.
        engine[bolt].flags = .deadMonster
        engine[bolt].state.origin = start
        engine[bolt].state.oldOrigin = start
        engine[bolt].state.angles = direction.directionAngles
        self[bolt].velocity = Float(speed) * direction
        self[bolt].movement = .flyMissile
        engine[bolt].clipMask = .shotMask
        engine[bolt].solidity = .box
        engine[bolt].state.effects = effects
        engine[bolt].state.model = engine.modelIndex(named: "models/objects/laser/tris.md2")
        engine[bolt].state.sound = engine.soundIndex(named: "misc/lasfly.wav")
        engine[bolt].owner = engine.reference(to: number)
        self[bolt].touch = .blasterBolt
        self[bolt].nextThink = level.time + 2
        self[bolt].think = .free
        self[bolt].damage = damage
        self[bolt].className = "bolt"
        self[bolt].spawnFlags = cause == .hyperblaster ? 1 : cause == .mapBlaster ? 2 : 0
        engine.link(bolt)
        try letMonsterDodge(shotOf: number, from: start, along: direction, speed: speed, in: &engine)
        let query = TraceQuery(from: engine[number].state.origin, to: start, box: .point, mask: .shotMask)
        let hit = engine.trace(query, passing: bolt)
        guard hit.trace.fraction < 1 else { return }
        engine[bolt].state.origin = start + -10 * direction
        try touch(bolt, by: hit.entity ?? .world, contact: nil, in: &engine)
    }

    /// Lets a bolt hurt what it meets (`blaster_touch`).
    ///
    /// - Parameters:
    ///   - number: The bolt.
    ///   - other: What it meets.
    ///   - contact: Where it meets it, or `nil`.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchBolt(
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
        // id's code read the plane through a null pointer when a bolt began inside of something that can be hurt.
        let normal = contact?.normal ?? .zero
        let flags = self[number].spawnFlags
        if self[other].vulnerability != .none {
            var hit = Hit(
                from: number, at: origin, along: self[number].velocity, normal: normal, damage: self[number].damage,
                knockback: 1, options: .isEnergy,
                cause: flags & 1 != 0 ? .hyperblaster : flags & 2 != 0 ? .mapBlaster : .blaster)
            hit.attacker = owner
            try hurt(other, by: hit, in: &engine)
        } else {
            showHit(.blaster, at: origin, normal: normal, in: &engine)
        }
        free(number, in: &engine)
    }
}
