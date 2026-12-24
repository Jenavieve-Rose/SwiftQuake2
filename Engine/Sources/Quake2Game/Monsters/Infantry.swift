// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_infantry.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the infantry (`monster_infantry`), who fires a machine gun and hits with the butt of it.
///
/// ```swift
/// Infantry.spawn(number, world: &world, engine: &engine)
/// ```
enum Infantry: Monster {
    static let abilities: MonsterAbilities = [.shoots, .idles]

    /// The files of the infantry's sounds.
    private enum Sound {
        /// He is hurt, the first way.
        static let pain1 = "infantry/infpain1.wav"

        /// He is hurt, the other way.
        static let pain2 = "infantry/infpain2.wav"

        /// His head comes off.
        static let death1 = "infantry/infdeth1.wav"

        /// He falls.
        static let death2 = "infantry/infdeth2.wav"

        /// His gun fires. id registers it and never plays it.
        static let gunshot = "infantry/infatck1.wav"

        /// He cocks his gun.
        static let cock = "infantry/infatck3.wav"

        /// He swings his gun.
        static let swing = "infantry/infatck2.wav"

        /// His blow lands.
        static let hit = "infantry/melee2.wav"

        /// He sees a player.
        static let sight = "infantry/infsght1.wav"

        /// He walks about. id registers it and never plays it.
        static let search = "infantry/infsrch1.wav"

        /// He stands about.
        static let idle = "infantry/infidle1.wav"

        /// All sounds, in id's order.
        static let all = [pain1, pain2, death1, death2, gunshot, cock, swing, hit, sight, search, idle]
    }

    /// Where the gun points in each picture of the death in which it goes on firing, from the way he looks
    /// (`aimangles`).
    private static let deathAim: [SIMD3<Float>] = [
        SIMD3(0, 5, 0), SIMD3(10, 15, 0), SIMD3(20, 25, 0), SIMD3(25, 35, 0), SIMD3(30, 40, 0), SIMD3(30, 45, 0),
        SIMD3(25, 50, 0), SIMD3(20, 40, 0), SIMD3(15, 35, 0), SIMD3(40, 35, 0), SIMD3(70, 35, 0), SIMD3(90, 35, 0),
    ]

    /// Makes an entity an infantry (`SP_monster_infantry`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/infantry/tris.md2"),
            box: BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32)), health: 100, gibHealth: -40,
            mass: 200)
        begin(number, as: .infantry, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .stand: try stand(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .lieDead: lieDead(number, world: &world, engine: &engine)
        case .fireMachineGun: try fireMachineGun(number, world: &world, engine: &engine)
        case .duckDown: world.duck(number, in: &engine)
        case .duckHold: world.holdUntilPauseEnds(number)
        case .duckUp: world.standUp(number, in: &engine)
        case .cockGun: cockGun(number, world: &world, engine: &engine)
        case .keepFiring:
            try fireMachineGun(number, world: &world, engine: &engine)
            world.holdUntilPauseEnds(number)
        case .swing: engine.play(Sound.swing, of: number, on: .weapon)
        case .smack: try smack(number, world: &world, engine: &engine)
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
        begin(.fidget, by: number, world: &world)
        engine.play(Sound.idle, of: number, on: .voice, attenuation: 2)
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

    // MARK: Fighting

    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.sight, of: number, on: .body)
    }

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let isClose = world.distanceClass(from: number, to: enemy, in: engine) == .melee
        begin(isClose ? .attack2 : .attack1, by: number, world: &world)
    }

    static func dodge(
        _ number: EntityNumber, shotOf attacker: EntityNumber, after time: Float, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {
        guard Double(world.random.unitValue()) <= 0.25 else { return }
        if engine.entity(world[number].enemy) == nil { world[number].enemy = engine.reference(to: attacker) }
        begin(.duck, by: number, world: &world)
    }

    /// Cocks the gun and decides how long the burst lasts (`infantry_cock_gun`).
    ///
    /// - Parameters:
    ///   - number: The infantry.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func cockGun(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        engine.play(Sound.cock, of: number, on: .weapon)
        let count = (world.random.next() & 15) + 3 + 7
        world[number].monster.pauseEnd = world.level.time(after: Double(count) * LevelState.frameTime)
    }

    /// Fires a bullet, at the enemy or as the body falls (`InfantryMachineGun`).
    ///
    /// - Parameters:
    ///   - number: The infantry.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fireMachineGun(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let flashes = MonsterWeapon.infantryMachineGun.flashes
        let frame = engine[number].state.frame
        let isShooting = frame == Picture.attak111
        // The other pictures that fire are the twelve from `death211`.
        let index = isShooting ? 0 : 1 + Int(frame) - Int(Picture.death211)
        guard flashes.indices.contains(index) else { return }
        let muzzle = world.muzzle(flashes[index], of: number, in: engine)
        var direction = muzzle.axes.forward
        if !isShooting {
            direction = AngleAxes(angles: engine[number].state.angles - deathAim[index - 1]).forward
        } else if let enemy = engine.entity(world[number].enemy) {
            var target = engine[enemy].state.origin + -0.2 * world[enemy].velocity
            target.z += Float(world[enemy].viewHeight)
            direction = target - muzzle.start
            direction.normalize()
        }
        try world.fire(
            .bullet(damage: 3, knockback: 4), from: number, at: muzzle.start, along: direction, flash: flashes[index],
            in: &engine)
    }

    /// Hits the enemy with the butt of the gun (`infantry_smack`).
    ///
    /// - Parameters:
    ///   - number: The infantry.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func smack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let damage = 5 + world.random.next() % 5
        let aim = SIMD3(EnemyDistance.reach, 0, 0)
        guard try world.strike(by: number, aim, damage: damage, knockback: 50, in: &engine) else { return }
        engine.play(Sound.hit, of: number, on: .weapon)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number), engine.value(of: "skill") != 3 else { return }
        let isFirst = world.random.next() % 2 == 0
        begin(isFirst ? .pain1 : .pain2, by: number, world: &world)
        engine.play(isFirst ? Sound.pain1 : Sound.pain2, of: number, on: .voice)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health <= world[number].gibHealth {
            try world.tearApart(number, into: .flesh, damage: damage, in: &engine)
        } else if world.beginsToDie(number) {
            let falls: [(move: Move, sound: String)] = [
                (.death1, Sound.death2), (.death2, Sound.death1), (.death3, Sound.death2),
            ]
            let fall = falls[Int(world.random.next() % 3)]
            begin(fall.move, by: number, world: &world)
            engine.play(fall.sound, of: number, on: .voice)
        }
    }

    /// Lets the body lie still, and lets flies come to it (`infantry_dead`).
    ///
    /// - Parameters:
    ///   - number: The infantry.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func lieDead(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        let box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
        world.lieDead(number, box: box, in: &engine)
        world.planFlies(for: number)
    }
}
