// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_boss32.c.
import Quake2Foundation
import Quake2Networking

extension Makron {
    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let chance = Double(world.random.unitValue())
        let move: Move = chance <= 0.3 ? .attack3 : chance <= 0.6 ? .attack4 : .attack5
        begin(move, by: number, world: &world)
    }

    static func decideAttack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        world.decideBossAttack(of: number, in: &engine)
    }

    /// Lets the Makron fire its BFG10K at its enemy (`makronBFG`).
    ///
    /// - Parameters:
    ///   - number: The Makron.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func fireBFG(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let flash = MonsterWeapon.makronBFG.flashes[0]
        let start = world.muzzle(flash, of: number, in: engine).start
        var direction = world.eyes(of: enemy, in: engine) - start
        direction.normalize()
        engine.play(Sound.attackBFG, of: number, on: .voice)
        try world.fire(
            .bfg(damage: 50, speed: 300, radius: 300), from: number, at: start, along: direction, flash: flash,
            in: &engine)
    }

    /// Notes where the enemy is, to aim the railgun there a little later (`MakronSaveloc`).
    ///
    /// - Parameters:
    ///   - number: The Makron.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func rememberTarget(
        _ number: EntityNumber, world: inout GameWorld, engine: borrowing some GameEngine
    ) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        world[number].firstPosition = world.eyes(of: enemy, in: engine)
    }

    /// Lets the Makron fire its railgun at the place that it has noted (`MakronRailgun`).
    ///
    /// - Parameters:
    ///   - number: The Makron.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func fireRailgun(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard engine.entity(world[number].enemy) != nil else { return }
        let flash = MonsterWeapon.makronRailgun.flashes[0]
        let start = world.muzzle(flash, of: number, in: engine).start
        var direction = world[number].firstPosition - start
        direction.normalize()
        try world.fire(
            .rail(damage: 50, knockback: 100), from: number, at: start, along: direction, flash: flash, in: &engine)
    }

    /// Lets the Makron fire one bolt of its hyperblaster, which sweeps from side to side (`MakronHyperblaster`).
    ///
    /// - Parameters:
    ///   - number: The Makron.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func fireHyperblaster(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let frame = Int32(engine[number].state.frame)
        let flashes = MonsterWeapon.makronBlaster.flashes
        let shot = Int(frame) - Int(Picture.attak405)
        guard flashes.indices.contains(shot) else { return }
        let start = world.muzzle(flashes[shot], of: number, in: engine).start
        var angles = SIMD3<Float>.zero
        if let enemy = engine.entity(world[number].enemy) {
            angles.x = (world.eyes(of: enemy, in: engine) - start).directionAngles.x
        }
        let turn = engine[number].state.angles.y
        if frame <= Int32(Picture.attak413) {
            angles.y = turn - Float(10 * (frame - Int32(Picture.attak413)))
        } else {
            angles.y = turn + Float(10 * (frame - Int32(Picture.attak421)))
        }
        try world.fire(
            .bolt(damage: 15, speed: 1000, effects: .blaster), from: number, at: start,
            along: AngleAxes(angles: angles).forward, flash: flashes[shot], in: &engine)
    }
}
