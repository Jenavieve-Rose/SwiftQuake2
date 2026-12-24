// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_mutant.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the mutant (`monster_mutant`), which claws at its enemy and leaps on it.
///
/// ```swift
/// Mutant.spawn(number, world: &world, engine: &engine)
/// ```
enum Mutant: Monster {
    static let abilities: MonsterAbilities = [.idles, .searches, .shoots, .hits]

    /// The files of the mutant's sounds, in id's order.
    enum Sound {
        /// It swings a claw.
        static let swing = "mutant/mutatck1.wav"

        /// The left claw hits.
        static let hitLeft = "mutant/mutatck2.wav"

        /// The right claw hits.
        static let hitRight = "mutant/mutatck3.wav"

        /// It dies.
        static let death = "mutant/mutdeth1.wav"

        /// It stands about.
        static let idle = "mutant/mutidle1.wav"

        /// It is hurt, one way.
        static let pain1 = "mutant/mutpain1.wav"

        /// It is hurt, the other way.
        static let pain2 = "mutant/mutpain2.wav"

        /// It sees a player, or leaps.
        static let sight = "mutant/mutsght1.wav"

        /// It walks about.
        static let search = "mutant/mutsrch1.wav"

        /// It puts a foot down, the first way.
        static let step1 = "mutant/step1.wav"

        /// It puts a foot down, the second way.
        static let step2 = "mutant/step2.wav"

        /// It puts a foot down, the third way.
        static let step3 = "mutant/step3.wav"

        /// It lands.
        static let thud = "mutant/thud1.wav"

        /// All sounds.
        static let all = [
            swing, hitLeft, hitRight, death, idle, pain1, pain2, sight, search, step1, step2, step3, thud,
        ]
    }

    /// Makes an entity a mutant (`SP_monster_mutant`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/mutant/tris.md2"),
            box: BoundingBox(from: SIMD3(-32, -32, -24), to: SIMD3(32, 32, 48)), health: 300, gibHealth: -120,
            mass: 300)
        begin(number, as: .mutant, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .idleLoop:
            if Double(world.random.unitValue()) < 0.75 { world[number].monster.nextFrame = Picture.stand155 }
        case .stand: try stand(number, world: &world, engine: &engine)
        case .walkLoop: begin(.walk, by: number, world: &world)
        case .step: step(number, world: &world, engine: &engine)
        case .hitLeft:
            try claw(number, side: engine[number].box.minimum.x, sound: Sound.hitLeft, world: &world, engine: &engine)
        case .hitRight:
            try claw(number, side: engine[number].box.maximum.x, sound: Sound.hitRight, world: &world, engine: &engine)
        case .checkRefire: checkRefire(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .jumpTakeOff: takeOff(number, world: &world, engine: &engine)
        case .checkLanding: checkLanding(number, world: &world, engine: &engine)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
            world.lieDead(number, box: box, in: &engine)
            world.planFlies(for: number)
        }
    }

    // MARK: Getting about

    static func stand(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.stand, by: number, world: &world)
    }

    static func idle(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.idle, by: number, world: &world)
        engine.play(Sound.idle, of: number, on: .voice, attenuation: 2)
    }

    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.startWalk, by: number, world: &world)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(world[number].monster.flags.contains(.standsGround) ? .stand : .run, by: number, world: &world)
    }

    static func search(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.search, of: number, on: .voice)
    }

    /// Lets one of the three sounds of a footfall be heard (`mutant_step`).
    ///
    /// - Parameters:
    ///   - number: The mutant.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func step(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        let sounds = [Sound.step1, Sound.step2, Sound.step3]
        engine.play(sounds[Int((world.random.next() + 1) % 3)], of: number, on: .voice)
    }

    // MARK: Clawing

    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.sight, of: number, on: .voice)
    }

    static func hit(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.attack, by: number, world: &world)
    }

    /// Strikes with one of the claws (`mutant_hit_left` and `mutant_hit_right`).
    ///
    /// - Parameters:
    ///   - number: The mutant.
    ///   - side: How far to the right of the mutant the claw is.
    ///   - sound: What is heard if it hits.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func claw(
        _ number: EntityNumber, side: Float, sound: String, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let aim = SIMD3(EnemyDistance.reach, side, 8)
        let damage = 10 + world.random.next() % 5
        let hits = try world.strike(by: number, aim, damage: damage, knockback: 100, in: &engine)
        engine.play(hits ? sound : Sound.swing, of: number, on: .weapon)
    }

    /// Lets a mutant claw again at an enemy within reach (`mutant_check_refire`).
    ///
    /// - Parameters:
    ///   - number: The mutant.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func checkRefire(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) {
        guard let enemy = engine.entity(world[number].enemy), engine[enemy].isInUse, world[enemy].health > 0
        else { return }
        let isFierce = engine.value(of: "skill") == 3 && Double(world.random.unitValue()) < 0.5
        if isFierce || world.distanceClass(from: number, to: enemy, in: engine) == .melee {
            world[number].monster.nextFrame = Picture.attack09
        }
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number), engine.value(of: "skill") != 3 else { return }
        let chance = Double(world.random.unitValue())
        let pain: (sound: String, move: Move) =
            chance < 0.33
            ? (Sound.pain1, .pain1) : chance < 0.66 ? (Sound.pain2, .pain2) : (Sound.pain1, .pain3)
        engine.play(pain.sound, of: number, on: .voice)
        begin(pain.move, by: number, world: &world)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health <= world[number].gibHealth {
            try world.tearApart(number, into: .flesh, damage: damage, in: &engine)
        } else if world.beginsToDie(number) {
            engine.play(Sound.death, of: number, on: .voice)
            engine[number].state.skin = 1
            begin(Double(world.random.unitValue()) < 0.5 ? .death1 : .death2, by: number, world: &world)
        }
    }
}
