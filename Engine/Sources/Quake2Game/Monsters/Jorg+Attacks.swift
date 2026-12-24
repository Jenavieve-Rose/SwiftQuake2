// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_boss31.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension Jorg {
    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if Double(world.random.unitValue()) <= 0.75 {
            engine.play(Sound.attack1, of: number, on: .voice)
            engine[number].state.sound = engine.soundIndex(named: Sound.spinning)
            begin(.startAttack1, by: number, world: &world)
        } else {
            engine.play(Sound.attack2, of: number, on: .voice)
            begin(.attack2, by: number, world: &world)
        }
    }

    static func decideAttack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        world.decideBossAttack(of: number, in: &engine)
    }

    /// Lets Jorg fire its BFG10K at its enemy (`jorgBFG`).
    ///
    /// - Parameters:
    ///   - number: Jorg.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func fireBFG(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let flash = MonsterWeapon.jorgBFG.flashes[0]
        let start = world.muzzle(flash, of: number, in: engine).start
        var direction = world.eyes(of: enemy, in: engine) - start
        direction.normalize()
        engine.play(Sound.attack2, of: number, on: .voice)
        try world.fire(
            .bfg(damage: 50, speed: 300, radius: 200), from: number, at: start, along: direction, flash: flash,
            in: &engine)
    }

    /// Lets Jorg fire both of its machine guns, the left one first (`jorg_firebullet`).
    ///
    /// - Parameters:
    ///   - number: Jorg.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func fireMachineGuns(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let left = MonsterWeapon.jorgMachineGunLeft.flashes[0]
        try fireMachineGun(left, of: number, world: &world, engine: &engine)
        let right = MonsterWeapon.jorgMachineGunRight.flashes[0]
        try fireMachineGun(right, of: number, world: &world, engine: &engine)
    }

    /// Lets one machine gun of Jorg fire a bullet (`jorg_firebullet_left` and `jorg_firebullet_right`).
    ///
    /// - Parameters:
    ///   - flash: The place on Jorg that flashes.
    ///   - number: Jorg.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fireMachineGun(
        _ flash: MonsterFlash, of number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let start = world.muzzle(flash, of: number, in: engine).start
        var target = engine[enemy].state.origin + Float(-0.2) * world[enemy].velocity
        target.z += Float(world[enemy].viewHeight)
        var direction = target - start
        direction.normalize()
        try world.fire(
            .bullet(damage: 6, knockback: 4), from: number, at: start, along: direction, flash: flash, in: &engine)
    }
}

extension GameWorld {
    /// Decides whether Jorg or the Makron attacks, who look past windows (`Jorg_CheckAttack` and
    /// `Makron_CheckAttack`).
    ///
    /// - Parameters:
    ///   - number: The monster, which has an enemy.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it attacks from the next frame on.
    mutating func decideBossAttack(of number: EntityNumber, in engine: inout some GameEngine) -> Bool {
        guard let kind = monster(number), let enemy = engine.entity(self[number].enemy) else { return false }
        if self[enemy].health > 0 {
            let mask: Contents = [.solid, .monster, .slime, .lava]
            let hit = Self.trace(
                from: eyes(of: number, in: engine), to: eyes(of: enemy, in: engine), passing: number, mask,
                in: &engine)
            guard hit.entity == enemy else { return false }
        }
        let distance = distanceClass(from: number, to: enemy, in: engine)
        self[number].idealYaw = (engine[enemy].state.origin - engine[number].state.origin).yaw
        if distance == .melee {
            self[number].monster.attackStyle = kind.abilities.contains(.hits) ? .melee : .missile
            return true
        }
        guard kind.abilities.contains(.shoots), level.time >= self[number].monster.nextAttack, distance != .far
        else { return false }
        var chance: Float = distance == .near ? 0.4 : 0.2
        if self[number].monster.flags.contains(.standsGround) { chance = 0.4 }
        if random.unitValue() < chance {
            self[number].monster.attackStyle = .missile
            self[number].monster.nextAttack = level.time + 2 * random.unitValue()
            return true
        }
        if self[number].flags.contains(.flies) {
            self[number].monster.attackStyle = Double(random.unitValue()) < 0.3 ? .sliding : .straight
        }
        return false
    }
}
