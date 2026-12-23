// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of func_wall, func_object, func_explosive and misc_explobox in id's game/g_misc.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets a brush model run through its pictures, if its map says so.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - bits: The two bits that say it: at the usual speed, and fast.
    ///   - engine: What the game can ask of the server.
    private func setAnimation(
        of number: EntityNumber, bits: (usual: Int32, fast: Int32), in engine: inout some GameEngine
    ) {
        let flags = self[number].spawnFlags
        if flags & bits.usual != 0 { engine[number].state.effects.insert(.animatesAll) }
        if flags & bits.fast != 0 { engine[number].state.effects.insert(.animatesAllFast) }
    }

    /// Lets a hidden brush model appear.
    ///
    /// What is in its place dies.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func appear(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        engine[number].solidity = .brushModel
        engine[number].flags.remove(.hidden)
        try clearSpace(for: number, in: &engine)
    }

    // MARK: Walls

    /// Makes a wall, which may only be there at times (`SP_func_wall`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnWall(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].movement = .push
        try setModel(of: number, in: &engine)
        setAnimation(of: number, bits: (8, 16), in: &engine)
        let isAlwaysThere = self[number].spawnFlags & 7 == 0
        let isThereAtFirst = self[number].spawnFlags & 4 != 0
        if !isAlwaysThere {
            self[number].spawnFlags |= 1
            if isThereAtFirst, self[number].spawnFlags & 2 == 0 {
                engine.log("func_wall START_ON without TOGGLE\n")
                self[number].spawnFlags |= 2
            }
            self[number].use = .wall
        }
        if isAlwaysThere || isThereAtFirst {
            engine[number].solidity = .brushModel
        } else {
            engine[number].solidity = .none
            engine[number].flags.insert(.hidden)
        }
        engine.link(number)
    }

    /// Lets a wall appear or go away (`func_wall_use`).
    ///
    /// - Parameters:
    ///   - number: The wall.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useWall(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if engine[number].solidity == .none {
            try appear(number, in: &engine)
        } else {
            engine[number].solidity = .none
            engine[number].flags.insert(.hidden)
        }
        engine.link(number)
        if self[number].spawnFlags & 2 == 0 { self[number].use = nil }
    }

    // MARK: Things that fall

    /// Makes a brush model that falls when nothing holds it (`SP_func_object`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnObject(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try setModel(of: number, in: &engine)
        engine[number].box.minimum += 1
        engine[number].box.maximum -= 1
        if self[number].damage == 0 { self[number].damage = 100 }
        self[number].movement = .push
        if self[number].spawnFlags == 0 {
            engine[number].solidity = .brushModel
            self[number].think = .objectRelease
            self[number].nextThink = level.time(after: 2 * LevelState.frameTime)
        } else {
            engine[number].solidity = .none
            self[number].use = .object
            engine[number].flags.insert(.hidden)
        }
        setAnimation(of: number, bits: (2, 4), in: &engine)
        engine[number].clipMask = .monsterSolidMask
        engine.link(number)
    }

    /// Lets an object fall (`func_object_release`).
    ///
    /// - Parameter number: The object.
    mutating func releaseObject(_ number: EntityNumber) {
        self[number].movement = .toss
        self[number].touch = .objectCrush
    }

    /// Lets a hidden object appear and fall (`func_object_use`).
    ///
    /// - Parameters:
    ///   - number: The object.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useObject(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].use = nil
        try appear(number, in: &engine)
        releaseObject(number)
    }

    /// Lets an object crush what it falls on (`func_object_touch`).
    ///
    /// - Parameters:
    ///   - number: The object.
    ///   - other: What it met.
    ///   - contact: Where it met it, or `nil`.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchObject(
        _ number: EntityNumber, by other: EntityNumber, contact: Contact?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let contact, contact.normal.z >= 1, self[other].vulnerability != .none else { return }
        let hit = Hit(
            from: number, at: engine[number].state.origin, damage: self[number].damage, knockback: 1, cause: .crush)
        try hurt(other, by: hit, in: &engine)
    }

    // MARK: Things that break

    /// Makes a brush model that can break (`SP_func_explosive`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnExplosive(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard !engine.isDeathmatch else {
            free(number, in: &engine)
            return
        }
        self[number].movement = .push
        _ = engine.modelIndex(named: "models/objects/debris1/tris.md2")
        _ = engine.modelIndex(named: "models/objects/debris2/tris.md2")
        try setModel(of: number, in: &engine)
        if self[number].spawnFlags & 1 != 0 {
            engine[number].flags.insert(.hidden)
            engine[number].solidity = .none
            self[number].use = .explosiveSpawn
        } else {
            engine[number].solidity = .brushModel
            if self[number].keys.name != nil { self[number].use = .explosive }
        }
        setAnimation(of: number, bits: (2, 4), in: &engine)
        if self[number].use != .explosive {
            if self[number].health == 0 { self[number].health = 100 }
            self[number].death = .explosive
            self[number].vulnerability = .hurt
        }
        engine.link(number)
    }

    /// Lets a hidden explosive appear (`func_explosive_spawn`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func showExplosive(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].use = nil
        try appear(number, in: &engine)
        engine.link(number)
    }

    /// Breaks an entity into pieces (`func_explosive_explode`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - inflictor: What breaks it, from which the pieces fly away.
    ///   - attacker: Who is to blame.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func breakExplosive(
        _ number: EntityNumber, by inflictor: EntityNumber, attacker: EntityNumber?,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        // The origin of a brush model is that of the map, so its middle is taken.
        let size = 0.5 * engine[number].size
        let origin = engine[number].absoluteBox.minimum + size
        engine[number].state.origin = origin
        self[number].vulnerability = .none
        try explodeByDamage(of: number, attacker: attacker, cause: .explosive, in: &engine)
        var direction = engine[number].state.origin - engine[inflictor].state.origin
        direction.normalize()
        self[number].velocity = 150 * direction
        let mass = self[number].mass == 0 ? 75 : self[number].mass
        let chunks = [
            ("models/objects/debris1/tris.md2", mass / 100, 8), ("models/objects/debris2/tris.md2", mass / 25, 16),
        ]
        for (index, chunk) in chunks.enumerated() where chunk.1 > 0 {
            for _ in 0..<min(Int(chunk.1), chunk.2) {
                let point = randomPoint(around: origin, within: 0.5 * size)
                try throwDebris(from: number, chunk.0, speed: Float(index + 1), at: point, in: &engine)
            }
        }
        let entity = engine.reference(to: number)
        try useTargets(of: number, activator: attacker, in: &engine)
        guard isPresent(entity, in: engine) else { return }
        if self[number].damage != 0 {
            replaceWithExplosion(number, in: &engine)
        } else {
            free(number, in: &engine)
        }
    }
}
