// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of a turret's driver of id's game/g_turret.c.
import Foundation
import Quake2Foundation
import Quake2Networking

/// The behaviour of the driver of a turret (`turret_driver`), an infantry who sits on the gun and aims it.
///
/// He neither walks nor turns by himself: the turret moves him.
///
/// ```swift
/// TurretDriver.spawn(number, world: &world, engine: &engine)
/// ```
enum TurretDriver: Monster {
    typealias Move = Infantry.Move
    typealias Act = Infantry.Act

    static let abilities: MonsterAbilities = []

    static let scale = Infantry.scale

    static func pictures(of move: Move) -> MonsterMove<Act> {
        Infantry.pictures(of: move)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        try Infantry.perform(act, by: number, world: &world, engine: &engine)
    }

    static func stand(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        try Infantry.stand(number, world: &world, engine: &engine)
    }

    // He can't get off the turret, so there is nothing that he does here.
    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    // He can't get off the turret, so there is nothing that he does here.
    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    // id gave him no function for pain.
    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {}

    /// Lets a driver die, and frees his turret (`turret_driver_die`).
    ///
    /// - Parameters:
    ///   - number: The driver.
    ///   - hit: The hit that killed him.
    ///   - damage: How much health it cost.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if let leader = engine.entity(world[number].teamLeader) {
            var part: EntityNumber? = leader
            while let current = part {
                part = engine.entity(world[current].nextInTeam)
                if part == number {
                    world[current].nextInTeam = nil
                    break
                }
            }
            engine[leader].owner = nil
        }
        world[number].teamLeader = nil
        world[number].flags.remove(.followsTeam)
        if let gun = engine.entity(world[number].targetEntity) {
            world[gun].aimAngles.x = 0
            engine[gun].owner = nil
        }
        try Infantry.die(number, by: hit, damage: damage, world: &world, engine: &engine)
    }

    /// Makes an entity the driver of a turret (`SP_turret_driver`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        world[number].movement = .push
        engine[number].solidity = .box
        engine[number].state.model = engine.modelIndex(named: "models/monsters/infantry/tris.md2")
        engine[number].box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
        world[number].health = 100
        world[number].gibHealth = 0
        world[number].mass = 200
        world[number].viewHeight = 24
        world[number].death = .monster
        world[number].monster.kind = .turretDriver
        world[number].flags.insert(.ignoresKnockback)
        world.level.monsterCount += 1
        engine[number].flags.insert(.monster)
        engine[number].state.renderFlags.insert(.interpolatesOrigin)
        world[number].vulnerability = .aimedAt
        world[number].use = .monster
        engine[number].clipMask = .monsterSolidMask
        engine[number].state.oldOrigin = engine[number].state.origin
        world[number].monster.flags.formUnion([.standsGround, .isDucking])
        world[number].keys.combatTarget = nil
        world.giveMapItem(to: number, in: &engine)
        world.planNextFrame(.driverStart, for: number)
        engine.link(number)
    }
}

extension GameWorld {
    /// The bit of a turret's `spawnflags` with which its driver tells it to fire.
    private static let firesNow: Int32 = 65536

    /// Seats a driver on his turret (`turret_driver_link`).
    ///
    /// - Parameters:
    ///   - number: The driver.
    ///   - engine: What the game can ask of the server.
    mutating func seatDriver(_ number: EntityNumber, in engine: inout some GameEngine) {
        planNextFrame(.driver, for: number)
        guard let gun = pickTarget(named: self[number].keys.target, in: &engine),
            let leader = engine.entity(self[gun].teamLeader)
        else {
            let place = engine[number].state.origin.consoleText
            engine.log("\(self[number].className ?? "") at \(place) has no turret\n")
            level.monsterCount -= 1
            free(number, in: &engine)
            return
        }
        self[number].targetEntity = engine.reference(to: gun)
        engine[gun].owner = engine.reference(to: number)
        engine[leader].owner = engine.reference(to: number)
        engine[number].state.angles = engine[gun].state.angles
        let way = engine[gun].state.origin - engine[number].state.origin
        let fromGun = engine[number].state.origin - engine[gun].state.origin
        let angle = Self.wholeTurns(removedFrom: fromGun.directionAngles).y
        self[number].muzzleOffset = SIMD3(SIMD3(way.x, way.y, 0).length, angle, fromGun.z)
        var last = leader
        while let next = engine.entity(self[last].nextInTeam) { last = next }
        self[last].nextInTeam = engine.reference(to: number)
        self[number].teamLeader = engine.reference(to: leader)
        self[number].flags.insert(.followsTeam)
    }

    /// Lets a driver aim his turret at a player, and fire it (`turret_driver_think`).
    ///
    /// - Parameters:
    ///   - number: The driver.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func aim(asDriver number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].nextThink = level.time(after: LevelState.frameTime)
        guard let gun = engine.entity(self[number].targetEntity) else { return }
        if let enemy = engine.entity(self[number].enemy), !engine[enemy].isInUse || self[enemy].health <= 0 {
            self[number].enemy = nil
        }
        if let enemy = engine.entity(self[number].enemy) {
            guard isVisible(enemy, from: number, in: &engine) else {
                self[number].monster.flags.insert(.hasLostSight)
                return
            }
            if self[number].monster.flags.contains(.hasLostSight) {
                self[number].monster.trailTime = level.time
                self[number].monster.flags.remove(.hasLostSight)
            }
        } else {
            guard try findEnemy(for: number, in: &engine) else { return }
            self[number].monster.trailTime = level.time
            self[number].monster.flags.remove(.hasLostSight)
        }
        guard let enemy = engine.entity(self[number].enemy) else { return }
        self[gun].aimAngles = (eyes(of: enemy, in: engine) - engine[gun].state.origin).directionAngles
        guard level.time >= self[number].monster.nextAttack else { return }
        let reactionTime = 3 - engine.value(of: "skill")
        guard level.time - self[number].monster.trailTime >= reactionTime else { return }
        self[number].monster.nextAttack = Float(Double(level.time + reactionTime) + 1)
        self[gun].spawnFlags |= Self.firesNow
    }

    // MARK: The turret

    /// Moves a driver with his turret, and lets it fire if he wants it to (the end of `turret_breach_think`).
    ///
    /// - Parameters:
    ///   - driver: The driver.
    ///   - number: The gun.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func moveDriver(
        _ driver: EntityNumber, with number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[driver].angularVelocity.x = self[number].angularVelocity.x
        self[driver].angularVelocity.y = self[number].angularVelocity.y
        let seat = self[driver].muzzleOffset
        let angles = engine[number].state.angles
        let origin = SIMD3<Double>(engine[number].state.origin)
        let radius = Double(seat.x)
        let yaw = Double(Float(Double(angles.y + seat.y) * (Double.pi * 2 / 360)))
        let pitch = Double(Float(Double(angles.x) * (Double.pi * 2 / 360)))
        let target = SIMD3(
            Self.eighths(origin.x + cos(yaw) * radius), Self.eighths(origin.y + sin(yaw) * radius),
            Self.eighths(origin.z + radius * tan(pitch) + Double(seat.z)))
        let way = SIMD3<Double>(target - engine[driver].state.origin)
        self[driver].velocity = SIMD3<Float>(way / LevelState.frameTime)
        guard self[number].spawnFlags & Self.firesNow != 0 else { return }
        try fireTurret(number, in: &engine)
        self[number].spawnFlags &= ~Self.firesNow
    }

    /// Returns a coordinate in whole eighths of a unit, as the players get it (`SnapToEights`).
    ///
    /// - Parameter value: The coordinate.
    /// - Returns: The nearest eighth.
    private static func eighths(_ value: Double) -> Float {
        let scaled = Float(value) * 8
        let rounded = Float(Double(scaled) + (scaled > 0 ? 0.5 : -0.5))
        return Float(0.125 * Double(Int32(truncatingLikeX86: Double(rounded))))
    }

    /// Lets a turret fire a rocket (`turret_breach_fire`).
    ///
    /// - Parameters:
    ///   - number: The gun.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func fireTurret(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let axes = AngleAxes(angles: engine[number].state.angles)
        let offset = self[number].muzzleOffset
        var start = engine[number].state.origin + offset.x * axes.forward
        start += offset.y * axes.right
        start += offset.z * axes.up
        let damage = Int32(truncatingLikeX86: Double(100 + random.unitValue() * 50))
        let speed = Int32(truncatingLikeX86: Double(550 + 50 * engine.value(of: "skill")))
        guard let leader = engine.entity(self[number].teamLeader), let driver = engine.entity(engine[leader].owner)
        else { return }
        try fireRocket(
            from: driver, at: start, along: axes.forward, damage: damage, speed: speed, radius: 150,
            radiusDamage: damage, in: &engine)
        let sound = engine.soundIndex(named: "weapons/rocklf1a.wav")
        engine.play(SoundRequest(sound, of: number, on: .weapon, at: start))
    }
}
