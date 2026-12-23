// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of trigger_push, trigger_hurt, trigger_gravity and trigger_monsterjump in id's game/g_trigger.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Pushing

    /// Makes a place that blows players away (`SP_trigger_push`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnPushField(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try prepareTrigger(number, in: &engine)
        windSound = engine.soundIndex(named: "misc/windfly.wav")
        self[number].touch = .push
        if self[number].speed == 0 { self[number].speed = 1000 }
        engine.link(number)
    }

    /// Blows away a player, a monster or a grenade (`trigger_push_touch`).
    ///
    /// - Parameters:
    ///   - number: The place.
    ///   - other: What is in it.
    ///   - engine: What the game can ask of the server.
    mutating func touchPushField(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) {
        let isGrenade = self[other].className == "grenade"
        if isGrenade || self[other].health > 0 {
            self[other].velocity = (self[number].speed * 10) * self[number].moveDirection
        }
        if !isGrenade, self[other].health > 0, isPlayer(other) {
            // Without this the player would be hurt as by a fall.
            let velocity = self[other].velocity
            self[player: other]?.oldVelocity = velocity
            if self[other].nextWindSound < level.time {
                self[other].nextWindSound = level.time(after: 1.5)
                engine.play(SoundRequest(windSound, of: other))
            }
        }
        if self[number].spawnFlags & 1 != 0 { free(number, in: &engine) }
    }

    // MARK: Hurting

    /// Makes a place that hurts (`SP_trigger_hurt`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnHurtField(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try prepareTrigger(number, in: &engine)
        self[number].noise = engine.soundIndex(named: "world/electro.wav")
        self[number].touch = .hurt
        if self[number].damage == 0 { self[number].damage = 5 }
        engine[number].solidity = self[number].spawnFlags & 1 != 0 ? .none : .trigger
        if self[number].spawnFlags & 2 != 0 { self[number].use = .hurt }
        engine.link(number)
    }

    /// Turns a place that hurts on or off (`hurt_use`).
    ///
    /// - Parameters:
    ///   - number: The place.
    ///   - engine: What the game can ask of the server.
    mutating func switchHurtField(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].solidity = engine[number].solidity == .none ? .trigger : .none
        engine.link(number)
        if self[number].spawnFlags & 2 == 0 { self[number].use = nil }
    }

    /// Hurts what is in the place (`hurt_touch`).
    ///
    /// Everyone in it is hurt when it goes off. In id's game they shared one timer and took turns (bug B-7.6).
    ///
    /// - Parameters:
    ///   - number: The place.
    ///   - other: What is in it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchHurtField(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard self[other].vulnerability != .none else { return }
        let flags = self[number].spawnFlags
        if self[number].timestamp <= level.time {
            self[number].timestamp = level.time(after: flags & 16 != 0 ? 1 : LevelState.frameTime)
            self[number].lastPulse = HurtPulse(time: level.time)
        }
        let victim = engine.reference(to: other)
        guard let pulse = self[number].lastPulse, pulse.time == level.time, !pulse.victims.contains(victim)
        else { return }
        self[number].lastPulse?.victims.append(victim)
        if flags & 4 == 0, level.frameNumber % 10 == 0 {
            engine.play(SoundRequest(self[number].noise, of: other))
        }
        let damage = self[number].damage
        let hit = Hit(
            from: number, at: engine[other].state.origin, damage: damage, knockback: damage,
            options: flags & 8 != 0 ? .ignoresProtection : [], cause: .trigger)
        try hurt(other, by: hit, in: &engine)
    }

    // MARK: Gravity and jumps

    /// Makes a place that changes the gravity of what is in it (`SP_trigger_gravity`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnGravityField(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard let gravity = spawnKeys.gravity else {
            let place = engine[number].state.origin.consoleText
            engine.log("trigger_gravity without gravity set at \(place)\n")
            free(number, in: &engine)
            return
        }
        try prepareTrigger(number, in: &engine)
        self[number].gravity = Float(Double(cText: gravity))
        self[number].touch = .gravity
    }

    /// Makes a place in which monsters jump (`SP_trigger_monsterjump`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnJumpField(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if self[number].speed == 0 { self[number].speed = 200 }
        if spawnKeys.height == 0 { spawnKeys.height = 200 }
        // The angle 0 would mean that the map says none.
        if engine[number].state.angles.y == 0 { engine[number].state.angles.y = 360 }
        try prepareTrigger(number, in: &engine)
        self[number].touch = .monsterJump
        self[number].moveDirection.z = Float(spawnKeys.height)
    }

    /// Lets a monster jump (`trigger_monsterjump_touch`).
    ///
    /// - Parameters:
    ///   - number: The place.
    ///   - other: What is in it.
    ///   - engine: What the game can ask of the server.
    mutating func touchJumpField(
        _ number: EntityNumber, by other: EntityNumber, in engine: borrowing some GameEngine
    ) {
        guard self[other].flags.isDisjoint(with: [.flies, .swims]), !engine[other].flags.contains(.deadMonster),
            engine[other].flags.contains(.monster)
        else { return }
        let direction = self[number].moveDirection
        // Even without ground, so that the jump clears the edge.
        self[other].velocity.x = direction.x * self[number].speed
        self[other].velocity.y = direction.y * self[number].speed
        guard engine.entity(self[other].ground) != nil else { return }
        self[other].ground = nil
        self[other].velocity.z = direction.z
    }
}
