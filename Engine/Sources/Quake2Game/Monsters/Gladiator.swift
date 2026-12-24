// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_gladiator.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the gladiator (`monster_gladiator`), who carries a cleaver and a railgun.
///
/// ```swift
/// Gladiator.spawn(number, world: &world, engine: &engine)
/// ```
enum Gladiator: Monster {
    static let abilities: MonsterAbilities = [.idles, .searches, .shoots, .hits]

    /// The files of the gladiator's sounds, in id's order.
    private enum Sound {
        /// It is hurt, one way.
        static let pain1 = "gladiator/pain.wav"

        /// It is hurt, the other way.
        static let pain2 = "gladiator/gldpain2.wav"

        /// It dies.
        static let death = "gladiator/glddeth2.wav"

        /// It charges its railgun.
        static let gun = "gladiator/railgun.wav"

        /// It swings its cleaver.
        static let swing = "gladiator/melee1.wav"

        /// The cleaver hits.
        static let cleaverHit = "gladiator/melee2.wav"

        /// The cleaver misses.
        static let cleaverMiss = "gladiator/melee3.wav"

        /// It stands about.
        static let idle = "gladiator/gldidle1.wav"

        /// It walks about.
        static let search = "gladiator/gldsrch1.wav"

        /// It sees a player.
        static let sight = "gladiator/sight.wav"

        /// All sounds.
        static let all = [pain1, pain2, death, gun, swing, cleaverHit, cleaverMiss, idle, search, sight]
    }

    /// Makes an entity a gladiator (`SP_monster_gladiator`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/gladiatr/tris.md2"),
            box: BoundingBox(from: SIMD3(-32, -32, -24), to: SIMD3(32, 32, 64)), health: 400, gibHealth: -175,
            mass: 400)
        begin(number, as: .gladiator, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .cleaverSwing: engine.play(Sound.swing, of: number, on: .weapon)
        case .strike: try cleave(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .fireRailgun: try fireRailgun(number, world: &world, engine: &engine)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
            world.lieDead(number, box: box, in: &engine)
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
        begin(.walk, by: number, world: &world)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(world[number].monster.flags.contains(.standsGround) ? .stand : .run, by: number, world: &world)
    }

    static func idle(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.idle, of: number, on: .voice, attenuation: 2)
    }

    static func search(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.search, of: number, on: .voice)
    }

    // MARK: Fighting

    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.sight, of: number, on: .voice)
    }

    static func hit(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.attackMelee, by: number, world: &world)
    }

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        // An enemy that is close is left to the cleaver.
        let range = (engine[number].state.origin - engine[enemy].state.origin).length
        guard range > EnemyDistance.reach + 32 else { return }
        engine.play(Sound.gun, of: number, on: .weapon)
        var aim = engine[enemy].state.origin
        aim.z += Float(world[enemy].viewHeight)
        world[number].firstPosition = aim
        begin(.attackGun, by: number, world: &world)
    }

    /// Swings the cleaver at the enemy (`GaldiatorMelee`).
    ///
    /// - Parameters:
    ///   - number: The gladiator.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func cleave(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let aim = SIMD3(EnemyDistance.reach, engine[number].box.minimum.x, -4)
        let damage = 20 + world.random.next() % 5
        let hits = try world.strike(by: number, aim, damage: damage, knockback: 300, in: &engine)
        engine.play(hits ? Sound.cleaverHit : Sound.cleaverMiss, of: number, on: .automatic)
    }

    /// Fires the railgun at where the enemy was when the gladiator began to charge it (`GladiatorGun`).
    ///
    /// - Parameters:
    ///   - number: The gladiator.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fireRailgun(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let flash = MonsterWeapon.gladiatorRailgun.flashes[0]
        let muzzle = world.muzzle(flash, of: number, in: engine)
        var direction = world[number].firstPosition - muzzle.start
        direction.normalize()
        try world.fire(
            .rail(damage: 50, knockback: 100), from: number, at: muzzle.start, along: direction, flash: flash,
            in: &engine)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        let isThrownUp = world[number].velocity.z > 100
        guard world.feelsPainNow(number) else {
            if isThrownUp, move(of: number, world: world) == .pain { begin(.painAir, by: number, world: &world) }
            return
        }
        let sound = Double(world.random.unitValue()) < 0.5 ? Sound.pain1 : Sound.pain2
        engine.play(sound, of: number, on: .voice)
        guard engine.value(of: "skill") != 3 else { return }
        begin(isThrownUp ? .painAir : .pain, by: number, world: &world)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health <= world[number].gibHealth {
            try world.tearApart(number, into: .flesh, damage: damage, in: &engine)
        } else if world.beginsToDie(number) {
            engine.play(Sound.death, of: number, on: .voice)
            begin(.death, by: number, world: &world)
        }
    }
}
