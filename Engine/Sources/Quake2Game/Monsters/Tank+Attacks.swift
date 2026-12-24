// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_tank.c.
import Quake2Foundation
import Quake2Networking

extension Tank {
    // MARK: Choosing

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        guard world[enemy].health >= 0 else {
            begin(.attackStrike, by: number, world: &world)
            world[number].monster.flags.remove(.isBrutal)
            return
        }
        let range = (engine[enemy].state.origin - engine[number].state.origin).length
        let chance = Double(world.random.unitValue())
        if range <= 125 {
            begin(chance < 0.4 ? .attackChain : .attackBlast, by: number, world: &world)
        } else if range <= 250 {
            begin(chance < 0.5 ? .attackChain : .attackBlast, by: number, world: &world)
        } else if chance < 0.33 {
            begin(.attackChain, by: number, world: &world)
        } else if chance < 0.66 {
            begin(.aimRockets, by: number, world: &world)
            world[number].nextPain = world.level.time + 5  // No pain for a while.
        } else {
            begin(.attackBlast, by: number, world: &world)
        }
    }

    /// Lets a tank fire its blaster once more, in a hard game, or lower it (`tank_reattack_blaster`).
    ///
    /// - Parameters:
    ///   - number: The tank.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func fireBlasterAgain(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) {
        if engine.value(of: "skill") >= 2, let enemy = engine.entity(world[number].enemy),
            world.isVisible(enemy, from: number, in: &engine), world[enemy].health > 0,
            Double(world.random.unitValue()) <= 0.6
        {
            begin(.reattackBlast, by: number, world: &world)
            return
        }
        begin(.attackPostBlast, by: number, world: &world)
    }

    /// Lets a tank fire another rocket, in a hard game, or lower its launcher (`tank_refire_rocket`).
    ///
    /// - Parameters:
    ///   - number: The tank.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func fireRocketAgain(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) {
        if engine.value(of: "skill") >= 2, let enemy = engine.entity(world[number].enemy), world[enemy].health > 0,
            world.isVisible(enemy, from: number, in: &engine), Double(world.random.unitValue()) <= 0.4
        {
            begin(.attackWithRockets, by: number, world: &world)
            return
        }
        begin(.lowerRockets, by: number, world: &world)
    }

    // MARK: Firing

    /// Fires a blaster's bolt at the enemy's eyes (`TankBlaster`).
    ///
    /// - Parameters:
    ///   - number: The tank.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func fireBlaster(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let frame = engine[number].state.frame
        let shot = frame == Picture.attak110 ? 0 : frame == Picture.attak113 ? 1 : 2
        let flash = MonsterWeapon.tankBlaster.flashes[shot]
        let muzzle = world.muzzle(flash, of: number, in: engine)
        let direction = world.eyes(of: enemy, in: engine) - muzzle.start
        try world.fire(
            .bolt(damage: 30, speed: 800, effects: .blaster), from: number, at: muzzle.start, along: direction,
            flash: flash, in: &engine)
    }

    /// Fires a rocket at the enemy's eyes (`TankRocket`).
    ///
    /// - Parameters:
    ///   - number: The tank.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func fireRocket(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let frame = engine[number].state.frame
        let shot = frame == Picture.attak324 ? 0 : frame == Picture.attak327 ? 1 : 2
        let flash = MonsterWeapon.tankRocket.flashes[shot]
        let muzzle = world.muzzle(flash, of: number, in: engine)
        var direction = world.eyes(of: enemy, in: engine) - muzzle.start
        direction.normalize()
        try world.fire(
            .rocket(damage: 50, speed: 550), from: number, at: muzzle.start, along: direction, flash: flash,
            in: &engine)
    }

    /// Fires a bullet of the machine gun, which sweeps to one side and back (`TankMachineGun`).
    ///
    /// - Parameters:
    ///   - number: The tank.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func fireMachineGun(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let frame = Int(engine[number].state.frame)
        let flashes = MonsterWeapon.tankMachineGun.flashes
        let shot = frame - Int(Picture.attak406)
        guard flashes.indices.contains(shot) else { return }
        let muzzle = world.muzzle(flashes[shot], of: number, in: engine)
        var angles = SIMD3<Float>()
        if let enemy = engine.entity(world[number].enemy) {
            angles.x = (world.eyes(of: enemy, in: engine) - muzzle.start).directionAngles.x
        }
        let yaw = engine[number].state.angles.y
        if frame <= Int(Picture.attak415) {
            angles.y = yaw - Float(8 * (frame - Int(Picture.attak411)))
        } else {
            angles.y = yaw + Float(8 * (frame - Int(Picture.attak419)))
        }
        try world.fire(
            .bullet(damage: 20, knockback: 4), from: number, at: muzzle.start,
            along: AngleAxes(angles: angles).forward, flash: flashes[shot], in: &engine)
    }
}
