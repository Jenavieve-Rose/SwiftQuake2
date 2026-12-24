// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_supertank.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of a supertank (`monster_supertank`), a boss with a chaingun and rockets.
///
/// ```swift
/// Supertank.spawn(number, world: &world, engine: &engine)
/// ```
enum Supertank: Monster {
    static let abilities: MonsterAbilities = [.shoots, .searches]

    /// The files of the supertank's sounds.
    private enum Sound {
        /// It is hurt a little.
        static let pain1 = "bosstank/btkpain1.wav"

        /// It is hurt badly.
        static let pain2 = "bosstank/btkpain2.wav"

        /// It is hurt more than a little.
        static let pain3 = "bosstank/btkpain3.wav"

        /// It dies.
        static let death = "bosstank/btkdeth1.wav"

        /// It searches in one way.
        static let search1 = "bosstank/btkunqv1.wav"

        /// It searches in the other way.
        static let search2 = "bosstank/btkunqv2.wav"

        /// Its treads turn.
        static let tread = "bosstank/btkengn1.wav"

        /// All sounds in id's order.
        static let all = [pain1, pain2, pain3, death, search1, search2, tread]
    }

    /// Makes an entity a supertank (`SP_monster_supertank`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/boss1/tris.md2"),
            box: BoundingBox(from: SIMD3(-64, -64, 0), to: SIMD3(64, 64, 112)), health: 1500, gibHealth: -500,
            mass: 800)
        begin(number, as: .supertank, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .treadSound: engine.play(Sound.tread, of: number, on: .voice)
        case .run: try run(number, world: &world, engine: &engine)
        case .explode: try world.explodeBoss(number, in: &engine)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-60, -60, 0), to: SIMD3(60, 60, 72))
            world.lieDead(number, box: box, in: &engine)
        case .fireRocket: try fireRocket(number, world: &world, engine: &engine)
        case .fireMachineGun: try fireMachineGun(number, world: &world, engine: &engine)
        case .reattack1: fireMachineGunAgain(number, world: &world, engine: &engine)
        }
    }

    // MARK: Getting about

    static func stand(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.stand, by: number, world: &world)
    }

    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.forward, by: number, world: &world)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(world[number].monster.flags.contains(.standsGround) ? .stand : .run, by: number, world: &world)
    }

    static func search(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let sound = Double(world.random.unitValue()) < 0.5 ? Sound.search1 : Sound.search2
        engine.play(sound, of: number, on: .voice)
    }

    // MARK: Fighting

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let range = (engine[enemy].state.origin - engine[number].state.origin).length
        // It fires rockets more often from afar.
        let usesChaingun = range <= 160 || Double(world.random.unitValue()) < 0.3
        begin(usesChaingun ? .attack1 : .attack2, by: number, world: &world)
    }

    /// Lets a supertank go on with its chaingun, or stop (`supertank_reattack1`).
    ///
    /// - Parameters:
    ///   - number: The supertank.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func fireMachineGunAgain(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) {
        if let enemy = engine.entity(world[number].enemy), world.isVisible(enemy, from: number, in: &engine),
            Double(world.random.unitValue()) < 0.9
        {
            begin(.attack1, by: number, world: &world)
            return
        }
        begin(.endAttack1, by: number, world: &world)
    }

    /// Fires a rocket at the enemy's eyes (`supertankRocket`).
    ///
    /// - Parameters:
    ///   - number: The supertank.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fireRocket(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let frame = engine[number].state.frame
        let shot = frame == Picture.attak28 ? 0 : frame == Picture.attak211 ? 1 : 2
        let flash = MonsterWeapon.supertankRocket.flashes[shot]
        let muzzle = world.muzzle(flash, of: number, in: engine)
        var direction = world.eyes(of: enemy, in: engine) - muzzle.start
        direction.normalize()
        try world.fire(
            .rocket(damage: 50, speed: 500), from: number, at: muzzle.start, along: direction, flash: flash,
            in: &engine)
    }

    /// Fires a bullet of the chaingun, level with the ground unless there is an enemy (`supertankMachineGun`).
    ///
    /// - Parameters:
    ///   - number: The supertank.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fireMachineGun(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let flashes = MonsterWeapon.supertankMachineGun.flashes
        let shot = Int(engine[number].state.frame) - Int(Picture.attak11)
        guard flashes.indices.contains(shot) else { return }
        let axes = AngleAxes(angles: SIMD3(0, engine[number].state.angles.y, 0))
        let start = engine[number].state.origin.projected(by: flashes[shot].offset, along: axes)
        var direction = axes.forward
        if let enemy = engine.entity(world[number].enemy) {
            var target = engine[enemy].state.origin + 0 * world[enemy].velocity
            target.z += Float(world[enemy].viewHeight)
            direction = target - start
            direction.normalize()
        }
        try world.fire(
            .bullet(damage: 6, knockback: 4), from: number, at: start, along: direction, flash: flashes[shot],
            in: &engine)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.level.time >= world[number].nextPain else { return }
        // A light hit doesn't always make it flinch.
        if damage <= 25, Double(world.random.unitValue()) < 0.2 { return }
        let skill = engine.value(of: "skill")
        // In a hard game it doesn't flinch while it fires rockets.
        if skill >= 2, (Picture.attak21...Picture.attak214).contains(engine[number].state.frame) { return }
        world[number].nextPain = world.level.time + 3
        guard skill != 3 else { return }
        let (sound, move): (String, Move) =
            damage <= 10
            ? (Sound.pain1, .pain1) : damage <= 25 ? (Sound.pain3, .pain2) : (Sound.pain2, .pain3)
        engine.play(sound, of: number, on: .voice)
        begin(move, by: number, world: &world)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.death, of: number, on: .voice)
        world[number].life = .dead
        world[number].vulnerability = .none
        world[number].count = 0
        begin(.death, by: number, world: &world)
    }
}
