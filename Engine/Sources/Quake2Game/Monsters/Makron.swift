// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_boss32.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the Makron (`monster_makron`), who comes out of the dying Jorg.
///
/// ```swift
/// Makron.spawn(number, world: &world, engine: &engine)
/// ```
enum Makron: Monster {
    static let abilities: MonsterAbilities = .shoots

    /// The pictures of the body that is left behind (`FRAME_death301` to `FRAME_death320`).
    private static let torsoPictures: ClosedRange<UInt16> = 346...365

    /// The files of the Makron's sounds.
    enum Sound {
        /// It is hurt a little.
        static let pain4 = "makron/pain3.wav"

        /// It is hurt badly.
        static let pain5 = "makron/pain2.wav"

        /// It is hurt very badly.
        static let pain6 = "makron/pain1.wav"

        /// It dies.
        static let death = "makron/death.wav"

        /// It sets down its left foot.
        static let stepLeft = "makron/step1.wav"

        /// It sets down its right foot.
        static let stepRight = "makron/step2.wav"

        /// It fires its BFG10K.
        static let attackBFG = "makron/bfg_fire.wav"

        /// Its brain bursts.
        static let splatter = "makron/brain1.wav"

        /// Its railgun gets ready.
        static let railUp = "makron/rail_up.wav"

        /// It pops up.
        static let popUp = "makron/popup.wav"

        /// It mocks, the first way.
        static let taunt1 = "makron/voice4.wav"

        /// It mocks, the second way.
        static let taunt2 = "makron/voice3.wav"

        /// It mocks, the third way.
        static let taunt3 = "makron/voice.wav"

        /// It breathes its last.
        static let hit = "makron/bhit.wav"

        /// The body that is left behind hisses.
        static let spine = "makron/spine.wav"

        /// All sounds that are known from the start, in id's order.
        static let all = [
            pain4, pain5, pain6, death, stepLeft, stepRight, attackBFG, splatter, railUp, popUp, taunt1, taunt2,
            taunt3, hit,
        ]
    }

    /// Makes the files of the Makron known before it is there (`MakronPrecache`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    static func precache(in engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        _ = engine.modelIndex(named: "models/monsters/boss3/rider/tris.md2")
    }

    /// Makes an entity the Makron (`SP_monster_makron`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        precache(in: &engine)
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/boss3/rider/tris.md2"),
            box: BoundingBox(from: SIMD3(-30, -30, 0), to: SIMD3(30, 30, 90)), health: 3000, gibHealth: -2000,
            mass: 500)
        begin(number, as: .makron, body, with: .sight, world: &world, engine: &engine)
    }

    /// Lets the Makron leap out of Jorg towards a player (`MakronSpawn`).
    ///
    /// - Parameters:
    ///   - number: The entity that becomes the Makron.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func appear(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        spawn(number, world: &world, engine: &engine)
        guard let player = engine.entity(world.level.sightClient) else { return }
        var way = engine[player].state.origin - engine[number].state.origin
        engine[number].state.angles.y = way.yaw
        way.normalize()
        world[number].velocity = SIMD3<Float>.zero + 400 * way
        world[number].velocity.z = 200
        world[number].ground = nil
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .stepLeft: engine.play(Sound.stepLeft, of: number, on: .body)
        case .stepRight: engine.play(Sound.stepRight, of: number, on: .body)
        case .popUp: engine.play(Sound.popUp, of: number, on: .body, attenuation: 0)
        case .taunt: taunt(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .breathe: engine.play(Sound.hit, of: number, on: .automatic, attenuation: 0)
        case .splatter: engine.play(Sound.splatter, of: number, on: .voice)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-60, -60, 0), to: SIMD3(60, 60, 72))
            world.lieDead(number, box: box, in: &engine)
        case .fireBFG: try fireBFG(number, world: &world, engine: &engine)
        case .fireHyperblaster: try fireHyperblaster(number, world: &world, engine: &engine)
        case .aimRailgun: engine.play(Sound.railUp, of: number, on: .weapon)
        case .rememberTarget: rememberTarget(number, world: &world, engine: engine)
        case .fireRailgun: try fireRailgun(number, world: &world, engine: &engine)
        }
    }

    /// Lets the Makron mock in one of three ways (`makron_taunt`).
    ///
    /// - Parameters:
    ///   - number: The Makron.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func taunt(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        let chance = Double(world.random.unitValue())
        let sound = chance <= 0.3 ? Sound.taunt1 : chance <= 0.6 ? Sound.taunt2 : Sound.taunt3
        engine.play(sound, of: number, on: .automatic, attenuation: 0)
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

    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.sight, by: number, world: &world)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.level.time >= world[number].nextPain else { return }
        if damage <= 25, Double(world.random.unitValue()) < 0.2 { return }
        world[number].nextPain = world.level.time + 3
        guard engine.value(of: "skill") != 3 else { return }
        if damage <= 40 {
            engine.play(Sound.pain4, of: number, on: .voice, attenuation: 0)
            begin(.pain4, by: number, world: &world)
        } else if damage <= 110 {
            engine.play(Sound.pain5, of: number, on: .voice, attenuation: 0)
            begin(.pain5, by: number, world: &world)
        } else if Double(world.random.unitValue()) <= (damage <= 150 ? 0.45 : 0.35) {
            engine.play(Sound.pain6, of: number, on: .voice, attenuation: 0)
            begin(.pain6, by: number, world: &world)
        }
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine[number].state.sound = .none
        if world[number].health <= world[number].gibHealth {
            let pieces = MonsterPieces(
                [MonsterPieces.Piece("sm_meat"), MonsterPieces.Piece("sm_metal", .metallic, count: 4)],
                head: MonsterPieces.Piece("gear", .metallic))
            try world.tearApart(number, into: pieces, damage: damage, in: &engine)
        } else if world.beginsToDie(number) {
            engine.play(Sound.death, of: number, on: .voice, attenuation: 0)
            try leaveTorso(of: number, world: &world, engine: &engine)
            begin(.death2, by: number, world: &world)
        }
    }

    // MARK: The body that is left behind

    /// Lets the upper body of a dying Makron stay behind (`makron_torso`).
    ///
    /// - Parameters:
    ///   - number: The Makron.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    private static func leaveTorso(
        of number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let torso = try world.spawn(in: &engine)
        engine[torso].state.origin = engine[number].state.origin
        engine[torso].state.angles = engine[number].state.angles
        engine[torso].state.origin.y -= 84
        world[torso].movement = .none
        engine[torso].solidity = .none
        engine[torso].box = BoundingBox(from: SIMD3(-8, -8, 0), to: SIMD3(8, 8, 8))
        engine[torso].state.frame = torsoPictures.lowerBound
        engine[torso].state.model = engine.modelIndex(named: "models/monsters/boss3/rider/tris.md2")
        world[torso].think = .makronTorso
        world[torso].nextThink = world.level.time(after: 2 * LevelState.frameTime)
        engine[torso].state.sound = engine.soundIndex(named: Sound.spine)
        engine.link(torso)
    }

    /// Shows the next picture of the body that is left behind (`makron_torso_think`).
    ///
    /// - Parameters:
    ///   - number: The body.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func twitchTorso(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        let next = engine[number].state.frame &+ 1
        engine[number].state.frame = next < torsoPictures.upperBound ? next : torsoPictures.lowerBound
        world[number].nextThink = world.level.time(after: LevelState.frameTime)
    }
}
