// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of path_corner, point_combat and light in id's game/g_misc.c, and of target_actor in m_actor.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Makes a small trigger that isn't seen.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - action: What happens when something touches it.
    ///   - height: How far it reaches up and down.
    ///   - engine: What the game can ask of the server.
    private mutating func placeCorner(
        _ number: EntityNumber, _ action: TouchAction, height: Float = 8, in engine: inout some GameEngine
    ) {
        engine[number].solidity = .trigger
        self[number].touch = action
        engine[number].box = BoundingBox(from: SIMD3(-8, -8, -height), to: SIMD3(8, 8, height))
        engine[number].flags.insert(.hidden)
        engine.link(number)
    }

    /// Sets off what an entity's path target names, as if it were its target.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func usePathTarget(
        of number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let path = self[number].keys.pathTarget else { return }
        let entity = engine.reference(to: number)
        let target = self[number].keys.target
        self[number].keys.target = path
        try useTargets(of: number, activator: activator, in: &engine)
        if isPresent(entity, in: engine) { self[number].keys.target = target }
    }

    // MARK: Corners

    /// Makes a corner of a path (`SP_path_corner`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnPathCorner(_ number: EntityNumber, in engine: inout some GameEngine) {
        guard self[number].keys.name != nil else {
            let place = engine[number].state.origin.consoleText
            engine.log("path_corner with no targetname at \(place)\n")
            free(number, in: &engine)
            return
        }
        placeCorner(number, .pathCorner, in: &engine)
    }

    /// Sends a monster to the next corner of its path (`path_corner_touch`).
    ///
    /// - Parameters:
    ///   - number: The corner.
    ///   - other: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchPathCorner(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard engine.entity(self[other].moveTarget) == number, engine.entity(self[other].enemy) == nil else { return }
        // The corner may remove itself with its targets, and still sends the monster on.
        let target = self[number].keys.target
        try usePathTarget(of: number, activator: other, in: &engine)
        var next = target.flatMap { pickTarget(named: $0, in: &engine) }
        if let corner = next, self[corner].spawnFlags & 1 != 0 {
            var origin = engine[corner].state.origin
            origin.z += engine[corner].box.minimum.z
            origin.z -= engine[other].box.minimum.z
            engine[other].state.origin = origin
            next = pickTarget(named: self[corner].keys.target, in: &engine)
            engine[other].state.event = .otherTeleport
        }
        self[other].goal = next.map { engine.reference(to: $0) }
        self[other].moveTarget = self[other].goal
        if self[number].wait != 0 {
            try rest(other, for: self[number].wait, in: &engine)
        } else if let next {
            self[other].idealYaw = (engine[next].state.origin - engine[other].state.origin).yaw
        } else {
            try rest(other, for: Self.endlessPause, in: &engine)
        }
    }

    /// Lets a monster stand still for a while.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - time: The seconds.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func rest(
        _ number: EntityNumber, for time: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].monster.pauseEnd = level.time + time
        try monster(number)?.stand(number, world: &self, engine: &engine)
    }

    /// Sends a monster on that has come to where it should fight (`point_combat_touch`).
    ///
    /// - Parameters:
    ///   - number: The place.
    ///   - other: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchCombatPoint(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard engine.entity(self[other].moveTarget) == number else { return }
        if let target = self[number].keys.target {
            self[other].keys.target = target
            let next = pickTarget(named: target, in: &engine)
            self[other].goal = next.map { engine.reference(to: $0) }
            self[other].moveTarget = self[other].goal
            if next == nil {
                let place = engine[number].state.origin.consoleText
                engine.log("\(self[number].className ?? "") at \(place) target \(target) does not exist\n")
                self[other].moveTarget = engine.reference(to: number)
            }
            self[number].keys.target = nil
        } else if self[number].spawnFlags & 1 != 0, self[other].flags.isDisjoint(with: [.swims, .flies]) {
            self[other].monster.flags.insert(.standsGround)
            try rest(other, for: Self.endlessPause, in: &engine)
        }
        if engine.entity(self[other].moveTarget) == number {
            self[other].keys.target = nil
            self[other].moveTarget = nil
            self[other].goal = self[other].enemy
            self[other].monster.flags.remove(.runsToCombatPoint)
        }
        let players = [self[other].enemy, self[other].oldEnemy, self[other].activator]
        let activator = players.compactMap { engine.entity($0) }.first { isPlayer($0) } ?? other
        try usePathTarget(of: number, activator: activator, in: &engine)
    }

    /// Makes a place where a monster should fight (`SP_point_combat`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnCombatPoint(_ number: EntityNumber, in engine: inout some GameEngine) {
        if engine.isDeathmatch {
            free(number, in: &engine)
        } else {
            placeCorner(number, .combatPoint, height: 16, in: &engine)
        }
    }

    /// Makes a corner of the path of an actor, where the actor can jump (`SP_target_actor`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnActorCorner(_ number: EntityNumber, in engine: inout some GameEngine) {
        if self[number].keys.name == nil {
            let place = engine[number].state.origin.consoleText
            engine.log("\(self[number].className ?? "") with no targetname at \(place)\n")
        }
        if self[number].spawnFlags & 1 != 0 {
            if self[number].speed == 0 { self[number].speed = 200 }
            if spawnKeys.height == 0 { spawnKeys.height = 200 }
            if engine[number].state.angles.y == 0 { engine[number].state.angles.y = 360 }
            self[number].moveDirection = engine[number].state.angles.moveDirection
            engine[number].state.angles = .zero
            self[number].moveDirection.z = Float(spawnKeys.height)
        }
        placeCorner(number, .actorCorner, in: &engine)
    }

    // MARK: Lights

    /// Makes a light that can be switched (`SP_light`).
    ///
    /// - Parameters:
    ///   - number: The entity, which goes away if nothing switches it.
    ///   - engine: What the game can ask of the server.
    mutating func spawnLight(_ number: EntityNumber, in engine: inout some GameEngine) {
        if self[number].keys.name == nil || engine.isDeathmatch {
            free(number, in: &engine)
        } else if self[number].style >= 32 {
            self[number].use = .light
            showLight(number, in: &engine)
        }
    }

    /// Tells the players whether a light is on.
    ///
    /// - Parameters:
    ///   - number: The light.
    ///   - engine: What the game can ask of the server.
    private func showLight(_ number: EntityNumber, in engine: inout some GameEngine) {
        let style = UInt8(truncatingIfNeeded: self[number].style)
        engine.setConfigString(.lightStyle(style), to: self[number].spawnFlags & 1 != 0 ? "a" : "m")
    }

    /// Switches a light (`light_use`).
    ///
    /// - Parameters:
    ///   - number: The light.
    ///   - engine: What the game can ask of the server.
    mutating func useLight(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].spawnFlags ^= 1
        showLight(number, in: &engine)
    }
}
