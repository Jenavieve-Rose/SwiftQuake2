// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_boss31.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of Jorg (`monster_jorg`), the armoured walker out of which the Makron comes when it dies.
///
/// ```swift
/// Jorg.spawn(number, world: &world, engine: &engine)
/// ```
enum Jorg: Monster {
    static let abilities: MonsterAbilities = [.shoots, .searches]

    /// The files of Jorg's sounds.
    enum Sound {
        /// It is hurt a little.
        static let pain1 = "boss3/bs3pain1.wav"

        /// It is hurt badly.
        static let pain2 = "boss3/bs3pain2.wav"

        /// It is hurt very badly.
        static let pain3 = "boss3/bs3pain3.wav"

        /// It dies.
        static let death = "boss3/bs3deth1.wav"

        /// It begins to fire its machine guns.
        static let attack1 = "boss3/bs3atck1.wav"

        /// It fires its BFG10K.
        static let attack2 = "boss3/bs3atck2.wav"

        /// It walks about, the first way.
        static let search1 = "boss3/bs3srch1.wav"

        /// It walks about, the second way.
        static let search2 = "boss3/bs3srch2.wav"

        /// It walks about, the third way.
        static let search3 = "boss3/bs3srch3.wav"

        /// It stands about.
        static let idle = "boss3/bs3idle1.wav"

        /// It sets down its left foot.
        static let stepLeft = "boss3/step1.wav"

        /// It sets down its right foot.
        static let stepRight = "boss3/step2.wav"

        /// Its guns fire.
        static let fireGun = "boss3/xfire.wav"

        /// Its body hits the ground.
        static let deathHit = "boss3/d_hit.wav"

        /// Its guns spin.
        static let spinning = "boss3/w_loop.wav"

        /// All sounds that are known from the start, in id's order.
        static let all = [
            pain1, pain2, pain3, death, attack1, attack2, search1, search2, search3, idle, stepLeft, stepRight,
            fireGun, deathHit,
        ]
    }

    /// Makes an entity Jorg (`SP_monster_jorg`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        Makron.precache(in: &engine)
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/boss3/rider/tris.md2"),
            model2: engine.modelIndex(named: "models/monsters/boss3/jorg/tris.md2"),
            box: BoundingBox(from: SIMD3(-80, -80, 0), to: SIMD3(80, 80, 140)), health: 3000, gibHealth: -2000,
            mass: 1000)
        begin(number, as: .jorg, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .idle: engine.play(Sound.idle, of: number, on: .voice)
        case .stepLeft: engine.play(Sound.stepLeft, of: number, on: .body)
        case .stepRight: engine.play(Sound.stepRight, of: number, on: .body)
        case .run: try run(number, world: &world, engine: &engine)
        case .releaseMakron: try releaseMakron(number, world: &world, engine: &engine)
        case .explode: try world.explodeBoss(number, in: &engine)
        case .lieDead: break  // id leaves this out; the explosion has taken its place.
        case .fireBFG: try fireBFG(number, world: &world, engine: &engine)
        case .attack1: begin(.attack1, by: number, world: &world)
        case .fireMachineGuns: try fireMachineGuns(number, world: &world, engine: &engine)
        case .reattack1: reattack(number, world: &world, engine: &engine)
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

    static func search(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let chance = Double(world.random.unitValue())
        let sound = chance <= 0.3 ? Sound.search1 : chance <= 0.6 ? Sound.search2 : Sound.search3
        engine.play(sound, of: number, on: .voice)
    }

    // MARK: Fighting

    /// Lets Jorg go on firing its machine guns, or stop them (`jorg_reattack1`).
    ///
    /// - Parameters:
    ///   - number: Jorg.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func reattack(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        if let enemy = engine.entity(world[number].enemy), world.isVisible(enemy, from: number, in: &engine),
            Double(world.random.unitValue()) < 0.9
        {
            begin(.attack1, by: number, world: &world)
        } else {
            engine[number].state.sound = .none
            begin(.endAttack1, by: number, world: &world)
        }
    }

    // MARK: Being hurt

    /// Returns whether Jorg is so busy with an attack that it takes no notice of a hit.
    ///
    /// - Parameters:
    ///   - number: Jorg.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` in a rare case.
    private static func shrugsOff(
        _ number: EntityNumber, world: inout GameWorld, engine: borrowing some GameEngine
    ) -> Bool {
        let frame = engine[number].state.frame
        let chances: [(ClosedRange<UInt16>, Double)] = [
            (Picture.attak101...Picture.attak108, 0.005), (Picture.attak109...Picture.attak114, 0.00005),
            (Picture.attak201...Picture.attak208, 0.005),
        ]
        for (frames, chance) in chances where frames.contains(frame) {
            if Double(world.random.unitValue()) <= chance { return true }
        }
        return false
    }

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.level.time >= world[number].nextPain else { return }
        if damage <= 40, Double(world.random.unitValue()) <= 0.6 { return }
        guard !shrugsOff(number, world: &world, engine: engine) else { return }
        world[number].nextPain = world.level.time + 3
        guard engine.value(of: "skill") != 3 else { return }
        if damage <= 50 {
            engine.play(Sound.pain1, of: number, on: .voice)
            engine[number].state.sound = .none
            begin(.pain1, by: number, world: &world)
        } else if damage <= 100 {
            engine.play(Sound.pain2, of: number, on: .voice)
            engine[number].state.sound = .none
            begin(.pain2, by: number, world: &world)
        } else if Double(world.random.unitValue()) <= 0.3 {
            engine.play(Sound.pain3, of: number, on: .voice)
            engine[number].state.sound = .none
            begin(.pain3, by: number, world: &world)
        }
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.death, of: number, on: .voice)
        world[number].life = .dead
        world[number].vulnerability = .none
        engine[number].state.sound = .none
        world[number].count = 0
        begin(.death, by: number, world: &world)
    }

    /// Lets the dying Jorg set the Makron free, who appears a little later (`MakronToss`).
    ///
    /// - Parameters:
    ///   - number: Jorg.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    private static func releaseMakron(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let makron = try world.spawn(in: &engine)
        world[makron].className = "monster_makron"
        world[makron].nextThink = world.level.time(after: 0.8)
        world[makron].think = .makronAppear
        world[makron].keys.target = world[number].keys.target
        engine[makron].state.origin = engine[number].state.origin
    }
}
