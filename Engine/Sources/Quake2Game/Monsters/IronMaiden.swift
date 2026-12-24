// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_chick.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of an iron maiden (`monster_chick`), who fires rockets and slashes.
///
/// ```swift
/// IronMaiden.spawn(number, world: &world, engine: &engine)
/// ```
enum IronMaiden: Monster {
    static let abilities: MonsterAbilities = [.shoots, .hits]

    /// The files of the iron maiden's sounds, in id's order.
    private enum Sound {
        /// It readies a rocket.
        static let prelaunch = "chick/chkatck1.wav"

        /// It launches a rocket.
        static let launch = "chick/chkatck2.wav"

        /// It swings at its enemy.
        static let swing = "chick/chkatck3.wav"

        /// Its swing lands.
        static let swingHit = "chick/chkatck4.wav"

        /// It reloads.
        static let reload = "chick/chkatck5.wav"

        /// It dies in one way.
        static let death1 = "chick/chkdeth1.wav"

        /// It dies in the other way.
        static let death2 = "chick/chkdeth2.wav"

        /// It falls down.
        static let fallDown = "chick/chkfall1.wav"

        /// It moans in one way.
        static let idle1 = "chick/chkidle1.wav"

        /// It moans in the other way.
        static let idle2 = "chick/chkidle2.wav"

        /// It is hurt in one way.
        static let pain1 = "chick/chkpain1.wav"

        /// It is hurt in a second way.
        static let pain2 = "chick/chkpain2.wav"

        /// It is hurt in a third way.
        static let pain3 = "chick/chkpain3.wav"

        /// It sees a player.
        static let sight = "chick/chksght1.wav"

        /// It searches.
        static let search = "chick/chksrch1.wav"

        /// All sounds.
        static let all = [
            prelaunch, launch, swing, swingHit, reload, death1, death2, fallDown, idle1, idle2, pain1, pain2, pain3,
            sight, search,
        ]
    }

    /// Makes an entity an iron maiden (`SP_monster_chick`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/bitch/tris.md2"),
            box: BoundingBox(from: SIMD3(-16, -16, 0), to: SIMD3(16, 16, 56)), health: 175, gibHealth: -70,
            mass: 200)
        begin(number, as: .ironMaiden, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .moan: moan(number, world: &world, engine: &engine)
        case .stand: try stand(number, world: &world, engine: &engine)
        case .fidget: fidget(number, world: &world)
        case .run: try run(number, world: &world, engine: &engine)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-16, -16, 0), to: SIMD3(16, 16, 16))
            world.lieDead(number, box: box, in: &engine)
        case .duckDown: world.duck(number, in: &engine)
        case .duckHold: world.holdUntilPauseEnds(number)
        case .duckUp: world.standUp(number, in: &engine)
        case .windUp: engine.play(Sound.prelaunch, of: number, on: .voice)
        case .attack1: begin(.attack1, by: number, world: &world)
        case .fireRocket: try fireRocket(number, world: &world, engine: &engine)
        case .reload: engine.play(Sound.reload, of: number, on: .voice)
        case .fireRocketAgain: fireRocketAgain(number, world: &world, engine: &engine)
        case .strike: try slashEnemy(number, world: &world, engine: &engine)
        case .slashAgain: slashAgain(number, world: &world, engine: &engine)
        case .slash: begin(.slash, by: number, world: &world)
        }
    }

    // MARK: Getting about

    static func stand(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.stand, by: number, world: &world)
    }

    /// Lets a standing iron maiden fidget now and then (`chick_fidget`).
    ///
    /// - Parameters:
    ///   - number: The iron maiden.
    ///   - world: The game's state.
    private static func fidget(_ number: EntityNumber, world: inout GameWorld) {
        guard !world[number].monster.flags.contains(.standsGround), Double(world.random.unitValue()) <= 0.3 else {
            return
        }
        begin(.fidget, by: number, world: &world)
    }

    /// Lets a fidgeting iron maiden moan (`ChickMoan`).
    ///
    /// - Parameters:
    ///   - number: The iron maiden.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func moan(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        let sound = Double(world.random.unitValue()) < 0.5 ? Sound.idle1 : Sound.idle2
        engine.play(sound, of: number, on: .voice, attenuation: 2)
    }

    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.walk, by: number, world: &world)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard !world[number].monster.flags.contains(.standsGround) else {
            begin(.stand, by: number, world: &world)
            return
        }
        let current = move(of: number, world: world)
        begin(current == .walk || current == .startRun ? .run : .startRun, by: number, world: &world)
    }

    // MARK: Fighting

    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.sight, of: number, on: .voice)
    }

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.startAttack1, by: number, world: &world)
    }

    static func hit(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.startSlash, by: number, world: &world)
    }

    static func dodge(
        _ number: EntityNumber, shotOf attacker: EntityNumber, after time: Float, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {
        guard Double(world.random.unitValue()) <= 0.25 else { return }
        if engine.entity(world[number].enemy) == nil { world[number].enemy = engine.reference(to: attacker) }
        begin(.duck, by: number, world: &world)
    }

    /// Lets an iron maiden slash at its enemy (`ChickSlash`).
    ///
    /// - Parameters:
    ///   - number: The iron maiden.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func slashEnemy(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let aim = SIMD3(EnemyDistance.reach, engine[number].box.minimum.x, 10)
        engine.play(Sound.swing, of: number, on: .weapon)
        let damage = 10 + world.random.next() % 6
        try world.strike(by: number, aim, damage: damage, knockback: 100, in: &engine)
    }

    /// Fires a rocket at the enemy's eyes (`ChickRocket`).
    ///
    /// - Parameters:
    ///   - number: The iron maiden.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fireRocket(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let flash = MonsterWeapon.chickRocket.flashes[0]
        let muzzle = world.muzzle(flash, of: number, in: engine)
        var direction = world.eyes(of: enemy, in: engine) - muzzle.start
        direction.normalize()
        try world.fire(
            .rocket(damage: 50, speed: 500), from: number, at: muzzle.start, along: direction, flash: flash,
            in: &engine)
    }

    /// Lets an iron maiden fire again, or lower its launcher (`chick_rerocket`).
    ///
    /// - Parameters:
    ///   - number: The iron maiden.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func fireRocketAgain(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) {
        if let enemy = engine.entity(world[number].enemy), world[enemy].health > 0,
            world.distanceClass(from: number, to: enemy, in: engine) > .melee,
            world.isVisible(enemy, from: number, in: &engine), Double(world.random.unitValue()) <= 0.6
        {
            begin(.attack1, by: number, world: &world)
            return
        }
        begin(.endAttack1, by: number, world: &world)
    }

    /// Lets an iron maiden slash again while its enemy is within reach (`chick_reslash`).
    ///
    /// - Parameters:
    ///   - number: The iron maiden.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func slashAgain(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) {
        if let enemy = engine.entity(world[number].enemy), world[enemy].health > 0,
            world.distanceClass(from: number, to: enemy, in: engine) == .melee,
            Double(world.random.unitValue()) <= 0.9
        {
            begin(.slash, by: number, world: &world)
            return
        }
        begin(.endSlash, by: number, world: &world)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number) else { return }
        let chance = Double(world.random.unitValue())
        let sound = chance < 0.33 ? Sound.pain1 : chance < 0.66 ? Sound.pain2 : Sound.pain3
        engine.play(sound, of: number, on: .voice)
        guard engine.value(of: "skill") != 3 else { return }
        begin(damage <= 10 ? .pain1 : damage <= 25 ? .pain2 : .pain3, by: number, world: &world)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health <= world[number].gibHealth {
            try world.tearApart(number, into: .flesh, damage: damage, in: &engine)
        } else if world.beginsToDie(number) {
            let isFirst = world.random.next() % 2 == 0
            begin(isFirst ? .death1 : .death2, by: number, world: &world)
            engine.play(isFirst ? Sound.death1 : Sound.death2, of: number, on: .voice)
        }
    }
}
