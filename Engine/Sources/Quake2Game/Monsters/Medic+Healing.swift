// SPDX-License-Identifier: GPL-2.0-or-later
// medic_FindDeadMonster and medic_cable_attack of id's game/m_medic.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension Medic {
    /// Where the cable leaves the medic, in front, to the right and above, from `FRAME_attack42` on
    /// (`medic_cable_offsets`).
    private static let cableOffsets: [SIMD3<Float>] = [
        SIMD3(45, -9.2, 15.5), SIMD3(48.4, -9.7, 15.2), SIMD3(47.8, -9.8, 15.8), SIMD3(47.3, -9.3, 14.3),
        SIMD3(45.4, -10.1, 13.1), SIMD3(41.9, -12.7, 12), SIMD3(37.8, -15.8, 11.2), SIMD3(34.3, -18.4, 10.7),
        SIMD3(32.7, -19.7, 10.4), SIMD3(32.7, -19.7, 10.4),
    ]

    /// Returns the strongest of the dead monsters that a medic sees (`medic_FindDeadMonster`).
    ///
    /// - Parameters:
    ///   - number: The medic.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The body, or `nil` if there is none that it can revive.
    static func findPatient(
        for number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) -> EntityNumber? {
        let origin = engine[number].state.origin
        var best: EntityNumber?
        var last: EntityNumber?
        while let other = world.entity(near: origin, within: 1024, after: last, in: engine) {
            last = other
            guard other != number, canBeRevived(other, world: world, engine: engine),
                world.isVisible(other, from: number, in: &engine)
            else { continue }
            if let best, world[other].maximumHealth <= world[best].maximumHealth { continue }
            best = other
        }
        return best
    }

    /// Returns whether an entity is a dead monster that lies still and that no medic has chosen yet.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if so. Flies around the body don't matter (bug B-9.12).
    private static func canBeRevived(
        _ number: EntityNumber, world: GameWorld, engine: borrowing some GameEngine
    ) -> Bool {
        guard engine[number].flags.contains(.monster), engine.entity(engine[number].owner) == nil else { return false }
        let body = world[number]
        guard !body.monster.flags.contains(.isFriend), body.monster.nextRevival <= world.level.time, body.health <= 0
        else { return false }
        return body.nextThink == 0 || body.think == .fliesArrive || body.think == .fliesLeave
    }

    /// Lets a medic go to a body.
    ///
    /// - Parameters:
    ///   - patient: The body, which becomes the medic's.
    ///   - number: The medic.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func goTo(
        _ patient: EntityNumber, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world[number].enemy = engine.reference(to: patient)
        engine[patient].owner = engine.reference(to: number)
        world[number].monster.flags.insert(.isMedic)
        try world.startFight(of: number, in: &engine)
    }

    /// Lets a medic hold a body with its cable, and bring it back to life in the end (`medic_cable_attack`).
    ///
    /// - Parameters:
    ///   - number: The medic.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func heal(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let patient = engine.entity(world[number].enemy), engine[patient].isInUse else { return }
        let frame = engine[number].state.frame
        let axes = AngleAxes(angles: engine[number].state.angles)
        let offset = cableOffsets[Int(frame - Picture.attack42)]
        let start = engine[number].state.origin.projected(by: offset, along: axes)
        guard reaches(patient, from: start, by: number, engine: &engine) else { return }
        if frame == Picture.attack43 {
            engine.play(Sound.hookHit, of: patient)
            world[patient].monster.flags.insert(.isBeingRevived)
        } else if frame == Picture.attack50, world[number].monster.flags.contains(.isMedic) {
            guard hasRoom(patient, world: world, engine: &engine) else {
                world[patient].monster.nextRevival = world.level.time + 5
                return world.leavePatient(of: number, in: &engine)
            }
            try revive(patient, by: number, world: &world, engine: &engine)
        } else if frame == Picture.attack44 {
            engine.play(Sound.hookHeal, of: number, on: .weapon)
        }
        var effect = TemporaryEntity(.medicCable)
        effect.entity = number
        // The beam begins in the middle of its first piece.
        effect.position = start + 8 * axes.forward
        effect.end = engine[patient].state.origin
        effect.end.z = engine[patient].absoluteBox.minimum.z + engine[patient].size.z / 2
        engine.send(
            .temporaryEntity(effect), to: .withinSight(of: engine[number].state.origin), isReliable: false)
    }

    /// Returns whether a medic's cable reaches a body.
    ///
    /// - Parameters:
    ///   - patient: The body.
    ///   - start: Where the cable leaves the medic.
    ///   - number: The medic.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if the body is too far away, too steep below or above, or behind something.
    private static func reaches(
        _ patient: EntityNumber, from start: SIMD3<Float>, by number: EntityNumber, engine: inout some GameEngine
    ) -> Bool {
        let place = engine[patient].state.origin
        let away = start - place
        guard away.length <= 256 else { return false }
        var pitch = away.directionAngles.x
        if pitch < -180 { pitch += 360 }
        guard abs(pitch) <= 45 else { return false }
        let contact = GameWorld.trace(from: start, to: place, passing: number, .shotMask, in: &engine)
        return contact.trace.fraction == 1 || contact.entity == patient
    }

    /// Returns whether a body has room to stand up (bug B-9.15).
    ///
    /// - Parameters:
    ///   - patient: The body.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if something stands in it.
    private static func hasRoom(
        _ patient: EntityNumber, world: GameWorld, engine: inout some GameEngine
    ) -> Bool {
        let place = engine[patient].state.origin
        let query = TraceQuery(
            from: place, to: place, box: world[patient].monster.livingBox, mask: .monsterSolidMask)
        return !engine.trace(query, passing: patient).trace.startsSolid
    }

    /// Brings a body back to life, as if the map had just placed it.
    ///
    /// - Parameters:
    ///   - patient: The body.
    ///   - number: The medic.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func revive(
        _ patient: EntityNumber, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world[patient].spawnFlags = 0
        world[patient].monster.flags = []
        world[patient].keys.target = nil
        world[patient].keys.name = nil
        world[patient].keys.combatTarget = nil
        world[patient].keys.deathTarget = nil
        engine[patient].owner = engine.reference(to: number)
        engine[patient].state.effects.remove(.flies)
        engine[patient].state.sound = .none
        try world.callSpawn(patient, in: &engine)
        engine[patient].owner = nil
        if let next = world[patient].think {
            world[patient].nextThink = world.level.time
            try world.think(patient, next, in: &engine)
        }
        world[patient].monster.flags.insert(.isBeingRevived)
        guard let enemy = engine.entity(world[number].oldEnemy), world.isPlayer(enemy) else { return }
        world[patient].enemy = world[number].oldEnemy
        try world.startFight(of: patient, in: &engine)
    }
}
