// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of misc_explobox in id's game/g_misc.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Makes a barrel that explodes (`SP_misc_explobox`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnBarrel(_ number: EntityNumber, in engine: inout some GameEngine) {
        guard !engine.isDeathmatch else {
            free(number, in: &engine)
            return
        }
        for index in 1...3 { _ = engine.modelIndex(named: "models/objects/debris\(index)/tris.md2") }
        engine[number].solidity = .box
        self[number].movement = .step
        self[number].keys.model = "models/objects/barrels/tris.md2"
        engine[number].state.model = engine.modelIndex(named: "models/objects/barrels/tris.md2")
        engine[number].box = BoundingBox(from: SIMD3(-16, -16, 0), to: SIMD3(16, 16, 40))
        if self[number].mass == 0 { self[number].mass = 400 }
        if self[number].health == 0 { self[number].health = 10 }
        if self[number].damage == 0 { self[number].damage = 150 }
        self[number].death = .barrel
        self[number].vulnerability = .hurt
        self[number].monster.flags = .staysOnLevel
        self[number].touch = .barrelPush
        self[number].think = .settleOnFloor
        self[number].nextThink = level.time(after: 2 * LevelState.frameTime)
        engine.link(number)
    }

    /// Pushes a barrel away from who walks into it (`barrel_touch`).
    ///
    /// - Parameters:
    ///   - number: The barrel.
    ///   - other: Who walks into it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func pushBarrel(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let ground = engine.entity(self[other].ground), ground != number else { return }
        let ratio = Float(self[other].mass) / Float(self[number].mass)
        let way = engine[number].state.origin - engine[other].state.origin
        try walk(number, toward: way.yaw, by: Float(Double(20 * ratio) * LevelState.frameTime), in: &engine)
    }

    /// Lets a barrel that was destroyed explode a little later (`barrel_delay`).
    ///
    /// - Parameters:
    ///   - number: The barrel.
    ///   - attacker: Who is to blame.
    ///   - engine: What the game can ask of the server.
    mutating func lightBarrel(
        _ number: EntityNumber, by attacker: EntityNumber?, in engine: inout some GameEngine
    ) {
        self[number].vulnerability = .none
        self[number].nextThink = level.time(after: 2 * LevelState.frameTime)
        self[number].think = .barrelExplode
        self[number].activator = attacker.map { engine.reference(to: $0) }
    }

    /// Lets a barrel explode (`barrel_explode`).
    ///
    /// - Parameters:
    ///   - number: The barrel.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func explodeBarrel(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let activator = engine.entity(self[number].activator)
        try explodeByDamage(of: number, attacker: activator, cause: .barrel, in: &engine)
        let origin = engine[number].state.origin
        let corner = engine[number].absoluteBox.minimum
        let size = engine[number].size
        let center = corner + 0.5 * size
        engine[number].state.origin = center
        let damage = self[number].damage
        let bigSpeed = Float(1.5 * Double(damage) / 200)
        for _ in 0..<2 {
            let point = randomPoint(around: center, within: size)
            try throwDebris(from: number, "models/objects/debris1/tris.md2", speed: bigSpeed, at: point, in: &engine)
        }
        let cornerSpeed = Float(1.75 * Double(damage) / 200)
        for offset: SIMD3<Float> in [[0, 0, 0], [size.x, 0, 0], [0, size.y, 0], [size.x, size.y, 0]] {
            try throwDebris(
                from: number, "models/objects/debris3/tris.md2", speed: cornerSpeed, at: corner + offset, in: &engine)
        }
        // id's code cut this to a whole number (bug B-7.9).
        let smallSpeed = Float(2 * Double(damage) / 200)
        for _ in 0..<8 {
            let point = randomPoint(around: center, within: size)
            try throwDebris(from: number, "models/objects/debris2/tris.md2", speed: smallSpeed, at: point, in: &engine)
        }
        engine[number].state.origin = origin
        let isOnGround = engine.entity(self[number].ground) != nil
        replaceWithExplosion(number, isOnGround ? .explosion2 : .explosion1, in: &engine)
    }
}
