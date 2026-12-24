// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_flipper.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the barracuda shark (`monster_flipper`), which swims and bites.
///
/// ```swift
/// Shark.spawn(number, world: &world, engine: &engine)
/// ```
enum Shark: Monster {
    static let abilities: MonsterAbilities = [.hits]

    /// The files of the shark's sounds, in id's order.
    private enum Sound {
        /// It is hurt.
        static let pain1 = "flipper/flppain1.wav"

        /// It is hurt, in the other way.
        static let pain2 = "flipper/flppain2.wav"

        /// It dies.
        static let death = "flipper/flpdeth1.wav"

        /// It snaps.
        static let chomp = "flipper/flpatck1.wav"

        /// A sound that the game never plays.
        static let attack = "flipper/flpatck2.wav"

        /// A sound that the game never plays.
        static let idle = "flipper/flpidle1.wav"

        /// A sound that the game never plays.
        static let search = "flipper/flpsrch1.wav"

        /// It sees a player.
        static let sight = "flipper/flpsght1.wav"

        /// All sounds.
        static let all = [pain1, pain2, death, chomp, attack, idle, search, sight]
    }

    /// Makes an entity a barracuda shark (`SP_monster_flipper`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/flipper/tris.md2"),
            box: BoundingBox(from: SIMD3(-16, -16, 0), to: SIMD3(16, 16, 32)), health: 50, gibHealth: -30,
            mass: 100, motion: .swims)
        begin(number, as: .shark, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .runLoop: begin(.runLoop, by: number, world: &world)
        case .run: begin(.runStart, by: number, world: &world)
        case .growl: engine.play(Sound.chomp, of: number, on: .weapon)
        case .bite:
            let aim = SIMD3(EnemyDistance.reach, 0, 0)
            try world.strike(by: number, aim, damage: 5, knockback: 0, in: &engine)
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
        begin(.startRun, by: number, world: &world)
    }

    // MARK: Fighting

    static func hit(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.attack, by: number, world: &world)
    }

    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.sight, of: number, on: .voice)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number), engine.value(of: "skill") != 3 else { return }
        if (world.random.next() + 1) % 2 == 0 {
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
        if world[number].health <= world[number].gibHealth {
            let pieces = MonsterPieces(
                [MonsterPieces.Piece("bone", count: 2), MonsterPieces.Piece("sm_meat", count: 2)],
                head: MonsterPieces.Piece("sm_meat"))
            try world.tearApart(number, into: pieces, damage: damage, in: &engine)
        } else if world.beginsToDie(number) {
            engine.play(Sound.death, of: number, on: .voice)
            begin(.death, by: number, world: &world)
        }
    }
}
