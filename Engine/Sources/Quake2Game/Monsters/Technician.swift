// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_float.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the technician (`monster_floater`), which shoots from the air, strikes and gives shocks.
///
/// ```swift
/// Technician.spawn(number, world: &world, engine: &engine)
/// ```
enum Technician: Monster {
    static let abilities: MonsterAbilities = [.idles, .shoots, .hits]

    /// The files of the technician's sounds, in id's order.
    private enum Sound {
        /// It gives a shock.
        static let zap = "floater/fltatck2.wav"

        /// It strikes.
        static let wham = "floater/fltatck3.wav"

        /// It dies.
        static let death = "floater/fltdeth1.wav"

        /// It floats about.
        static let idle = "floater/fltidle1.wav"

        /// It is hurt.
        static let pain1 = "floater/fltpain1.wav"

        /// It is hurt, in the other way.
        static let pain2 = "floater/fltpain2.wav"

        /// It sees a player.
        static let sight = "floater/fltsght1.wav"

        /// A sound that only players' games play.
        static let shot = "floater/fltatck1.wav"

        /// The sound that it always makes.
        static let engine = "floater/fltsrch1.wav"

        /// All sounds that are registered before the model.
        static let all = [zap, wham, death, idle, pain1, pain2, sight, shot]
    }

    /// Makes an entity a technician (`SP_monster_floater`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        engine[number].state.sound = engine.soundIndex(named: Sound.engine)
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/float/tris.md2"),
            box: BoundingBox(from: SIMD3(-24, -24, -24), to: SIMD3(24, 24, 32)), health: 200, gibHealth: -80,
            mass: 300, motion: .flies)
        let move: Move = Double(world.random.unitValue()) <= 0.5 ? .stand1 : .stand2
        begin(number, as: .technician, body, with: move, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .fireBlaster: try fire(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .wham: try wham(number, world: &world, engine: &engine)
        case .zap: try zap(number, world: &world, engine: &engine)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
            world.lieDead(number, box: box, in: &engine)
        }
    }

    // MARK: Getting about

    static func stand(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(Double(world.random.unitValue()) <= 0.5 ? .stand1 : .stand2, by: number, world: &world)
    }

    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.walk, by: number, world: &world)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(world[number].monster.flags.contains(.standsGround) ? .stand1 : .run, by: number, world: &world)
    }

    static func idle(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.idle, of: number, on: .voice, attenuation: 2)
    }

    // MARK: Fighting

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.attack1, by: number, world: &world)
    }

    static func hit(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(Double(world.random.unitValue()) < 0.5 ? .attack3 : .attack2, by: number, world: &world)
    }

    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.sight, of: number, on: .voice)
    }

    /// Lets the technician fire a bolt at its enemy (`floater_fire_blaster`).
    ///
    /// - Parameters:
    ///   - number: The technician.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fire(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let glowing = [Picture.attak104, Picture.attak107]
        let effects: EntityEffects = glowing.contains(engine[number].state.frame) ? .hyperblaster : []
        let flash = MonsterWeapon.floatBlaster.flashes[0]
        let start = world.muzzle(flash, of: number, in: engine).start
        let direction = world.eyes(of: enemy, in: engine) - start
        try world.fire(
            .bolt(damage: 1, speed: 1000, effects: effects), from: number, at: start, along: direction, flash: flash,
            in: &engine)
    }

    /// Lets the technician strike its enemy, which pulls the enemy closer (`floater_wham`).
    ///
    /// - Parameters:
    ///   - number: The technician.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func wham(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.wham, of: number, on: .weapon)
        let damage = 5 + world.random.next() % 6
        let aim = SIMD3(EnemyDistance.reach, 0, 0)
        try world.strike(by: number, aim, damage: damage, knockback: -50, in: &engine)
    }

    /// Lets the technician throw sparks, which hurt an enemy within reach (`floater_zap`).
    ///
    /// - Parameters:
    ///   - number: The technician.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func zap(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let direction = engine[enemy].state.origin - engine[number].state.origin
        let axes = AngleAxes(angles: engine[number].state.angles)
        let place = engine[number].state.origin.projected(by: SIMD3(18.5, -0.9, 10), along: axes)
        engine.play(Sound.zap, of: number, on: .weapon)
        var sparks = TemporaryEntity(.splash)
        sparks.count = 32
        sparks.position = place
        sparks.direction = direction
        sparks.color = 1
        engine.send(.temporaryEntity(sparks), to: .withinSight(of: place), isReliable: false)
        guard world.distanceClass(from: number, to: enemy, in: engine) == .melee,
            world.isVisible(enemy, from: number, in: &engine)
        else { return }
        let damage = 5 + world.random.next() % 6
        let shock = Hit(
            from: number, at: engine[enemy].state.origin, along: direction, damage: damage, knockback: -10,
            options: .isEnergy, cause: .unknown)
        try world.hurt(enemy, by: shock, in: &engine)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number), engine.value(of: "skill") != 3 else { return }
        if (world.random.next() + 1) % 3 == 0 {
            engine.play(Sound.pain1, of: number, on: .voice)
            begin(.pain1, by: number, world: &world)
        } else {
            engine.play(Sound.pain2, of: number, on: .voice)
            begin(.pain2, by: number, world: &world)
        }
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.death, of: number, on: .voice)
        world.replaceWithExplosion(number, in: &engine)
    }
}
