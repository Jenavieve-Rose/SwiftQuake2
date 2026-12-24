// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_flyer.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the flyer (`monster_flyer`), which shoots from the air and slashes with its blades.
///
/// ```swift
/// Flyer.spawn(number, world: &world, engine: &engine)
/// ```
enum Flyer: Monster {
    static let abilities: MonsterAbilities = [.idles, .shoots, .hits]

    /// The files of the flyer's sounds, in id's order.
    private enum Sound {
        /// It sees a player.
        static let sight = "flyer/flysght1.wav"

        /// It hovers about.
        static let idle = "flyer/flysrch1.wav"

        /// It is hurt.
        static let pain1 = "flyer/flypain1.wav"

        /// It is hurt, in the other way.
        static let pain2 = "flyer/flypain2.wav"

        /// It slashes.
        static let slash = "flyer/flyatck2.wav"

        /// It puts out its blades.
        static let blades = "flyer/flyatck1.wav"

        /// It dies.
        static let death = "flyer/flydeth1.wav"

        /// A sound that only players' games play.
        static let shot = "flyer/flyatck3.wav"

        /// The sound that it always makes.
        static let engine = "flyer/flyidle1.wav"

        /// All sounds that are registered before the model.
        static let all = [sight, idle, pain1, pain2, slash, blades, death, shot]
    }

    /// Makes an entity a flyer (`SP_monster_flyer`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        repairMapPlace(number, world: &world, engine: engine)
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/flyer/tris.md2"),
            box: BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32)), health: 50, gibHealth: 0, mass: 50,
            motion: .flies)
        engine[number].state.sound = engine.soundIndex(named: Sound.engine)
        begin(number, as: .flyer, body, with: .stand, world: &world, engine: &engine)
    }

    /// Lets the flyer of one place in the map `jail5` be called instead of walking a path (part of `SP_monster_flyer`).
    ///
    /// - Parameters:
    ///   - number: The flyer.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func repairMapPlace(
        _ number: EntityNumber, world: inout GameWorld, engine: borrowing some GameEngine
    ) {
        guard world.level.mapName.isEqualIgnoringASCIICase(to: "jail5"), engine[number].state.origin.z == -104 else {
            return
        }
        world[number].keys.name = world[number].keys.target
        world[number].keys.target = nil
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .nextMove: break  // id never sets what comes next, and never begins the moves that ask for it.
        case .run: try run(number, world: &world, engine: &engine)
        case .fireLeft: try fire(.first, from: number, world: &world, engine: &engine)
        case .fireRight: try fire(.second, from: number, world: &world, engine: &engine)
        case .popBlades: engine.play(Sound.blades, of: number, on: .voice)
        case .loopMelee: begin(.loopMelee, by: number, world: &world)
        case .slashLeft: try slash(engine[number].box.minimum.x, by: number, world: &world, engine: &engine)
        case .slashRight: try slash(engine[number].box.maximum.x, by: number, world: &world, engine: &engine)
        case .checkMelee: checkMelee(number, world: &world, engine: &engine)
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

    // MARK: Fighting

    /// Which of the flyer's two blasters fires.
    private enum Blaster: Int {
        /// The one on the left (`MZ2_FLYER_BLASTER_1`).
        case first

        /// The one on the right (`MZ2_FLYER_BLASTER_2`).
        case second
    }

    /// Lets the flyer fire a bolt at its enemy (`flyer_fire`).
    ///
    /// - Parameters:
    ///   - blaster: Which blaster fires.
    ///   - number: The flyer.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fire(
        _ blaster: Blaster, from number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let glowing = [Picture.attak204, Picture.attak207, Picture.attak210]
        let effects: EntityEffects = glowing.contains(engine[number].state.frame) ? .hyperblaster : []
        let flash = MonsterWeapon.flyerBlaster.flashes[blaster.rawValue]
        let start = world.muzzle(flash, of: number, in: engine).start
        let direction = world.eyes(of: enemy, in: engine) - start
        try world.fire(
            .bolt(damage: 1, speed: 1000, effects: effects), from: number, at: start, along: direction, flash: flash,
            in: &engine)
    }

    /// Lets the flyer cut with one of its blades (`flyer_slash_left` and `flyer_slash_right`).
    ///
    /// - Parameters:
    ///   - side: How far to the right of the flyer the blade is.
    ///   - number: The flyer.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func slash(
        _ side: Float, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let aim = SIMD3(EnemyDistance.reach, side, 0)
        try world.strike(by: number, aim, damage: 5, knockback: 0, in: &engine)
        engine.play(Sound.slash, of: number, on: .weapon)
    }

    /// Lets the flyer go on slashing while its enemy is within reach, or stop (`flyer_check_melee`).
    ///
    /// - Parameters:
    ///   - number: The flyer.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func checkMelee(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) {
        guard let enemy = engine.entity(world[number].enemy),
            world.distanceClass(from: number, to: enemy, in: engine) == .melee,
            Double(world.random.unitValue()) <= 0.8
        else { return begin(.endMelee, by: number, world: &world) }
        begin(.loopMelee, by: number, world: &world)
    }

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.attack2, by: number, world: &world)
    }

    static func hit(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.startMelee, by: number, world: &world)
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
        switch world.random.next() % 3 {
        case 0:
            engine.play(Sound.pain1, of: number, on: .voice)
            begin(.pain1, by: number, world: &world)
        case 1:
            engine.play(Sound.pain2, of: number, on: .voice)
            begin(.pain2, by: number, world: &world)
        default:
            engine.play(Sound.pain1, of: number, on: .voice)
            begin(.pain3, by: number, world: &world)
        }
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.death, of: number, on: .voice)
        world.replaceWithExplosion(number, in: &engine)
    }
}
