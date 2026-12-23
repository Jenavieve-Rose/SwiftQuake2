// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of target_temp_entity, target_speaker, target_help, target_secret, target_goal, target_explosion,
// target_splash, target_spawner and target_crosslevel_ in id's game/g_target.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Sounds and effects

    /// Shows the effect whose number a map says (`Use_Target_Tent`).
    ///
    /// id's code sent only a position, whatever the effect needs, so that the players' machines could lose track of
    /// the message. Here the other values are 0, and a number without an effect does nothing.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    func showEffect(of number: EntityNumber, in engine: inout some GameEngine) {
        guard let kind = TemporaryEntity.Kind(rawValue: UInt8(truncatingIfNeeded: self[number].style)) else { return }
        let origin = engine[number].state.origin
        var effect = TemporaryEntity(kind)
        effect.position = origin
        engine.send(.temporaryEntity(effect), to: .withinSight(of: origin), isReliable: false)
    }

    /// Makes an entity that plays a sound (`SP_target_speaker`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnSpeaker(_ number: EntityNumber, in engine: inout some GameEngine) {
        guard let noise = spawnKeys.noise else {
            let place = engine[number].state.origin.consoleText
            engine.log("target_speaker with no noise set at \(place)\n")
            return
        }
        self[number].noise = engine.soundIndex(named: noise.contains(".wav") ? noise : noise + ".wav")
        if self[number].volume == 0 { self[number].volume = 1 }
        switch self[number].attenuation {
        case 0: self[number].attenuation = 1
        case -1: self[number].attenuation = 0
        default: break
        }
        if self[number].spawnFlags & 1 != 0 { engine[number].state.sound = self[number].noise }
        self[number].use = .speaker
        engine.link(number)
    }

    /// Plays a speaker's sound, or turns it on or off if it goes on all the time (`Use_Target_Speaker`).
    ///
    /// - Parameters:
    ///   - number: The speaker.
    ///   - engine: What the game can ask of the server.
    func useSpeaker(_ number: EntityNumber, in engine: inout some GameEngine) {
        let speaker = self[number]
        if speaker.spawnFlags & 3 != 0 {
            engine[number].state.sound = engine[number].state.sound == .none ? speaker.noise : .none
            return
        }
        let channel: SoundChannel = speaker.spawnFlags & 4 != 0 ? [.voice, .reliable] : .voice
        engine.play(
            SoundRequest(
                speaker.noise, of: number, on: channel, volume: speaker.volume, attenuation: speaker.attenuation,
                at: engine[number].state.origin))
    }

    /// Shows a splash, which can hurt (`use_target_splash`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useSplash(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        let origin = engine[number].state.origin
        var effect = TemporaryEntity(.splash)
        effect.count = UInt8(truncatingIfNeeded: self[number].count)
        effect.position = origin
        effect.direction = self[number].moveDirection
        effect.color = UInt8(truncatingIfNeeded: self[number].soundSet)
        engine.send(.temporaryEntity(effect), to: .withinSight(of: origin), isReliable: false)
        try explodeByDamage(of: number, attacker: activator, cause: .splash, in: &engine)
    }

    /// Hurts everything near an entity as much as its map says, if it does.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - attacker: Who is to blame.
    ///   - cause: What the message about a death says.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func explodeByDamage(
        of number: EntityNumber, attacker: EntityNumber?, cause: CauseOfDeath, in engine: inout some GameEngine
    ) throws(EngineError) {
        let damage = self[number].damage
        guard damage != 0 else { return }
        try explode(
            number, attacker: attacker, damage: Float(damage), radius: Float(damage &+ 40), cause: cause,
            in: &engine)
    }

    /// Lets a target explode, and sets off its own targets (`target_explosion_explode`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireExplosion(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let origin = engine[number].state.origin
        var effect = TemporaryEntity(.explosion1)
        effect.position = origin
        engine.send(.temporaryEntity(effect), to: .withinHearing(of: origin), isReliable: false)
        let entity = engine.reference(to: number)
        let activator = engine.entity(self[number].activator)
        try explodeByDamage(of: number, attacker: activator, cause: .explosive, in: &engine)
        // The delay was for the explosion, not for the targets.
        let delay = self[number].delay
        self[number].delay = 0
        try useTargets(of: number, activator: engine.entity(self[number].activator), in: &engine)
        if isPresent(entity, in: engine) { self[number].delay = delay }
    }

    /// Lets a target explode now or after its delay (`use_target_explosion`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useExplosion(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].activator = activator.map { engine.reference(to: $0) }
        guard self[number].delay != 0 else {
            try fireExplosion(number, in: &engine)
            return
        }
        self[number].think = .explosionExplode
        self[number].nextThink = level.time + self[number].delay
    }

    // MARK: Objectives, secrets and goals

    /// Makes an entity that changes what the player's computer says (`SP_target_help`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnHelp(_ number: EntityNumber, in engine: inout some GameEngine) {
        if engine.isDeathmatch {
            free(number, in: &engine)
        } else if self[number].keys.message == nil {
            let place = engine[number].state.origin.consoleText
            engine.log("\(self[number].className ?? "") with no message at \(place)\n")
            free(number, in: &engine)
        } else {
            self[number].use = .help
        }
    }

    /// Changes what the player's computer says (`Use_Target_Help`).
    ///
    /// - Parameter number: The entity.
    mutating func useHelp(_ number: EntityNumber) {
        let text = String((self[number].keys.message ?? "").prefix(511))
        if self[number].spawnFlags & 1 != 0 {
            session.primaryObjective = text
        } else {
            session.secondaryObjective = text
        }
        session.objectiveChangeCount += 1
    }

    /// Makes a secret or a goal, which the level counts (`SP_target_secret` and `SP_target_goal`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - isSecret: Whether it is a secret.
    ///   - engine: What the game can ask of the server.
    mutating func spawnCounted(_ number: EntityNumber, isSecret: Bool, in engine: inout some GameEngine) {
        if engine.isDeathmatch {
            free(number, in: &engine)
            return
        }
        self[number].use = isSecret ? .secret : .goal
        self[number].noise = engine.soundIndex(named: spawnKeys.noise ?? "misc/secret.wav")
        engine[number].flags = .hidden
        guard isSecret else {
            level.goalCount += 1
            return
        }
        level.secretCount += 1
        // One secret of a retail map lacks its text.
        if level.mapName.isEqualIgnoringASCIICase(to: "mine3"),
            engine[number].state.origin == SIMD3(280, -2048, -624)
        {
            self[number].keys.message = "You have found a secret area."
        }
    }

    /// Counts a secret that was found or a goal that was reached (`use_target_secret` and `use_target_goal`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - isSecret: Whether it is a secret.
    ///   - activator: Whoever found it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useCounted(
        _ number: EntityNumber, isSecret: Bool, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(SoundRequest(self[number].noise, of: number, on: .voice))
        if isSecret {
            level.foundSecretCount += 1
        } else {
            level.reachedGoalCount += 1
            if level.reachedGoalCount == level.goalCount { engine.setConfigString(.music, to: "0") }
        }
        let entity = engine.reference(to: number)
        try useTargets(of: number, activator: activator, in: &engine)
        if isPresent(entity, in: engine) { free(number, in: &engine) }
    }

    // MARK: Spawning and other levels

    /// Makes an entity that makes others (`SP_target_spawner`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnSpawner(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].use = .spawner
        engine[number].flags = .hidden
        guard self[number].speed != 0 else { return }
        self[number].moveDirection = self[number].speed * engine[number].state.angles.moveDirection
        engine[number].state.angles = .zero
    }

    /// Makes an entity of the kind that a spawner's target names (`use_target_spawner`).
    ///
    /// - Parameters:
    ///   - number: The spawner.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useSpawner(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let new = try spawn(in: &engine)
        self[new].className = self[number].keys.target
        engine[new].state.origin = engine[number].state.origin
        engine[new].state.angles = engine[number].state.angles
        let entity = engine.reference(to: new)
        try callSpawn(new, in: &engine)
        // Some kinds go away at once, such as weapons whose rules forbid them. id's code linked the empty place.
        guard isPresent(entity, in: engine) else { return }
        engine.unlink(new)
        try clearSpace(for: new, in: &engine)
        engine.link(new)
        if self[number].speed != 0 { self[new].velocity = self[number].moveDirection }
    }

    /// Sets off a target if the triggers that it needs went off in other levels (`target_crosslevel_target_think`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func checkCrossLevel(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let needed = self[number].spawnFlags
        guard needed == session.crossLevelFlags & SessionState.crossTriggerMask & needed else { return }
        let entity = engine.reference(to: number)
        try useTargets(of: number, activator: number, in: &engine)
        if isPresent(entity, in: engine) { free(number, in: &engine) }
    }
}
