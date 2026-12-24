// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of turret_breach and turret_base in id's game/g_turret.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Makes the lower part of a turret, which only turns (`SP_turret_base`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnTurretBase(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        engine[number].solidity = .brushModel
        self[number].movement = .push
        try setModel(of: number, in: &engine)
        self[number].blocked = .turret
        engine.link(number)
    }

    /// Makes the gun of a turret (`SP_turret_breach`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnTurret(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try spawnTurretBase(number, in: &engine)
        if self[number].speed == 0 { self[number].speed = 50 }
        if self[number].damage == 0 { self[number].damage = 10 }
        if spawnKeys.minimumPitch == 0 { spawnKeys.minimumPitch = -30 }
        if spawnKeys.maximumPitch == 0 { spawnKeys.maximumPitch = 30 }
        if spawnKeys.maximumYaw == 0 { spawnKeys.maximumYaw = 360 }
        self[number].firstPosition = SIMD3(-1 * spawnKeys.minimumPitch, spawnKeys.minimumYaw, 0)
        self[number].secondPosition = SIMD3(-1 * spawnKeys.maximumPitch, spawnKeys.maximumYaw, 0)
        self[number].idealYaw = engine[number].state.angles.y
        self[number].aimAngles.y = self[number].idealYaw
        planNextFrame(.turretStart, for: number)
    }

    /// Finds the muzzle of a turret, and lets it begin to aim (`turret_breach_finish_init`).
    ///
    /// - Parameters:
    ///   - number: The gun.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func startTurret(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let origin = engine[number].state.origin
        if let target = self[number].keys.target {
            if let muzzle = pickTarget(named: target, in: &engine) {
                self[number].muzzleOffset = engine[muzzle].state.origin - origin
                free(muzzle, in: &engine)
            }
        } else {
            engine.log("\(self[number].className ?? "") at \(origin.consoleText) needs a target\n")
        }
        if let leader = engine.entity(self[number].teamLeader) { self[leader].damage = self[number].damage }
        self[number].think = .turretAim
        try aimTurret(number, in: &engine)
    }

    /// Turns a turret towards where it should aim (`turret_breach_think`).
    ///
    /// - Parameters:
    ///   - number: The gun.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func aimTurret(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].aimAngles = limitedAim(of: number)
        let current = Self.wholeTurns(removedFrom: engine[number].state.angles)
        var way = self[number].aimAngles - current
        way.z = 0
        let step = Double(self[number].speed) * LevelState.frameTime
        for axis in 0..<2 {
            if way[axis] < -180 { way[axis] += 360 } else if way[axis] > 180 { way[axis] -= 360 }
            if Double(way[axis]) > step { way[axis] = Float(step) }
            if Double(way[axis]) < -step { way[axis] = Float(-step) }
        }
        self[number].angularVelocity = Float(1 / LevelState.frameTime) * way
        self[number].nextThink = level.time(after: LevelState.frameTime)
        var next = engine.entity(self[number].teamLeader)
        while let part = next {
            self[part].angularVelocity.y = self[number].angularVelocity.y
            next = engine.entity(self[part].nextInTeam)
        }
        if let driver = engine.entity(engine[number].owner) { try moveDriver(driver, with: number, in: &engine) }
    }

    /// Returns where a turret should aim, as far as it can turn.
    ///
    /// - Parameter number: The gun.
    /// - Returns: The angles.
    private func limitedAim(of number: EntityNumber) -> SIMD3<Float> {
        let first = self[number].firstPosition
        let last = self[number].secondPosition
        var aim = Self.wholeTurns(removedFrom: self[number].aimAngles)
        if aim.x > 180 { aim.x -= 360 }
        if aim.x > first.x {
            aim.x = first.x
        } else if aim.x < last.x {
            aim.x = last.x
        }
        guard aim.y < first.y || aim.y > last.y else { return aim }
        func distance(to angle: Float) -> Float {
            let distance = abs(angle - aim.y)
            return abs(distance > 180 ? distance - 360 : distance)
        }
        aim.y = distance(to: first.y) < distance(to: last.y) ? first.y : last.y
        return aim
    }

    /// Returns angles from 0 to 360 (`AnglesNormalize`).
    ///
    /// - Parameter angles: The angles, of which the last isn't changed.
    /// - Returns: The angles without whole turns.
    static func wholeTurns(removedFrom angles: SIMD3<Float>) -> SIMD3<Float> {
        var result = angles
        for axis in 0..<2 {
            // An angle too big for a step of 360 to change would never end.
            guard abs(result[axis]) < 1e9 else { continue }
            while result[axis] > 360 { result[axis] -= 360 }
            while result[axis] < 0 { result[axis] += 360 }
        }
        return result
    }

    /// Lets a turret crush what is in its way (`turret_blocked`).
    ///
    /// - Parameters:
    ///   - number: The part of the turret.
    ///   - other: What is in its way.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func blockTurret(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard self[other].vulnerability != .none else { return }
        let leader = engine.entity(self[number].teamLeader) ?? number
        var hit = Hit(
            from: number, at: engine[other].state.origin, damage: self[leader].damage, knockback: 10, cause: .crush)
        hit.attacker = engine.entity(engine[leader].owner) ?? leader
        try hurt(other, by: hit, in: &engine)
    }
}
