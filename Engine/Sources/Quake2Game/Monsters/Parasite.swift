// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_parasite.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the parasite (`monster_parasite`), which drains its enemy through its tongue.
///
/// ```swift
/// Parasite.spawn(number, world: &world, engine: &engine)
/// ```
enum Parasite: Monster {
    static let abilities: MonsterAbilities = [.idles, .shoots]

    /// The files of the parasite's sounds, in id's order.
    enum Sound {
        /// It is hurt, one way.
        static let pain1 = "parasite/parpain1.wav"

        /// It is hurt, the other way.
        static let pain2 = "parasite/parpain2.wav"

        /// It dies.
        static let death = "parasite/pardeth1.wav"

        /// It shoots its tongue out.
        static let launch = "parasite/paratck1.wav"

        /// The tongue hits.
        static let impact = "parasite/paratck2.wav"

        /// It sucks.
        static let suck = "parasite/paratck3.wav"

        /// It pulls its tongue in.
        static let reelIn = "parasite/paratck4.wav"

        /// It sees a player.
        static let sight = "parasite/parsght1.wav"

        /// It taps its foot.
        static let tap = "parasite/paridle1.wav"

        /// It scratches.
        static let scratch = "parasite/paridle2.wav"

        /// It walks about, which nothing plays.
        static let search = "parasite/parsrch1.wav"

        /// All sounds.
        static let all = [pain1, pain2, death, launch, impact, suck, reelIn, sight, tap, scratch, search]
    }

    /// Makes an entity a parasite (`SP_monster_parasite`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/parasite/tris.md2"),
            box: BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 24)), health: 175, gibHealth: -50,
            mass: 250)
        begin(number, as: .parasite, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .fidget: begin(.fidget, by: number, world: &world)
        case .scratch: engine.play(Sound.scratch, of: number, on: .weapon, attenuation: 2)
        case .fidgetAgain:
            let goesOn = Double(world.random.unitValue()) <= 0.8
            begin(goesOn ? .fidget : .endFidget, by: number, world: &world)
        case .stand: try stand(number, world: &world, engine: &engine)
        case .tap: engine.play(Sound.tap, of: number, on: .weapon, attenuation: 2)
        case .run: begin(world[number].monster.flags.contains(.standsGround) ? .stand : .run, by: number, world: &world)
        case .walk: begin(.walk, by: number, world: &world)
        case .startRun: try run(number, world: &world, engine: &engine)
        case .launch: engine.play(Sound.launch, of: number, on: .weapon)
        case .drainAttack: try drain(number, world: &world, engine: &engine)
        case .reelIn: engine.play(Sound.reelIn, of: number, on: .weapon)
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

    static func idle(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.startFidget, by: number, world: &world)
    }

    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.startWalk, by: number, world: &world)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(world[number].monster.flags.contains(.standsGround) ? .stand : .startRun, by: number, world: &world)
    }

    // MARK: Fighting

    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.sight, of: number, on: .weapon)
    }

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.drain, by: number, world: &world)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number), engine.value(of: "skill") != 3 else { return }
        let sound = Double(world.random.unitValue()) < 0.5 ? Sound.pain1 : Sound.pain2
        engine.play(sound, of: number, on: .voice)
        begin(.pain1, by: number, world: &world)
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
