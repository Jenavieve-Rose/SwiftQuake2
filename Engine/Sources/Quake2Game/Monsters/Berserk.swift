// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_berserk.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the berserker (`monster_berserk`), who only fights hand to hand.
///
/// ```swift
/// Berserk.spawn(number, world: &world, engine: &engine)
/// ```
enum Berserk: Monster {
    static let abilities: MonsterAbilities = [.hits, .searches]

    /// The files of the berserker's sounds, in id's order.
    private enum Sound {
        /// It is hurt.
        static let pain = "berserk/berpain2.wav"

        /// It dies.
        static let death = "berserk/berdeth2.wav"

        /// It stands about.
        static let idle = "berserk/beridle1.wav"

        /// It swings its weapon.
        static let punch = "berserk/attack.wav"

        /// It walks about.
        static let search = "berserk/bersrch1.wav"

        /// It sees a player.
        static let sight = "berserk/sight.wav"

        /// All sounds.
        static let all = [pain, death, idle, punch, search, sight]
    }

    /// Makes an entity a berserker (`SP_monster_berserk`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/berserk/tris.md2"),
            box: BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32)), health: 240, gibHealth: -60,
            mass: 250)
        begin(number, as: .berserk, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .fidget: fidget(number, world: &world, engine: &engine)
        case .stand: try stand(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .swing: engine.play(Sound.punch, of: number, on: .weapon)
        case .attackSpike:
            let damage = 15 + world.random.next() % 6
            let aim = SIMD3(EnemyDistance.reach, 0, -24)
            try world.strike(by: number, aim, damage: damage, knockback: 400, in: &engine)
        case .attackClub:
            let aim = SIMD3(EnemyDistance.reach, engine[number].box.minimum.x, -4)
            let damage = 5 + world.random.next() % 6
            try world.strike(by: number, aim, damage: damage, knockback: 400, in: &engine)
        case .strike: break  // id never wrote what the blow does.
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

    /// Lets a standing berserker play with its weapon now and then (`berserk_fidget`).
    ///
    /// - Parameters:
    ///   - number: The berserker.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func fidget(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        guard !world[number].monster.flags.contains(.standsGround), Double(world.random.unitValue()) <= 0.15 else {
            return
        }
        begin(.standFidget, by: number, world: &world)
        engine.play(Sound.idle, of: number, on: .weapon, attenuation: 2)
    }

    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.walk, by: number, world: &world)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(world[number].monster.flags.contains(.standsGround) ? .stand : .run1, by: number, world: &world)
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
        begin(world.random.next() % 2 == 0 ? .attackSpike : .attackClub, by: number, world: &world)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number) else { return }
        engine.play(Sound.pain, of: number, on: .voice)
        guard engine.value(of: "skill") != 3 else { return }
        let isLight = damage < 20 || Double(world.random.unitValue()) < 0.5
        begin(isLight ? .pain1 : .pain2, by: number, world: &world)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health <= world[number].gibHealth {
            try world.tearApart(number, into: .flesh, damage: damage, in: &engine)
        } else if world.beginsToDie(number) {
            engine.play(Sound.death, of: number, on: .voice)
            begin(damage >= 50 ? .death1 : .death2, by: number, world: &world)
        }
    }
}
