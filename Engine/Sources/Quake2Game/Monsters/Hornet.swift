// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_boss2.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// The behaviour of a hornet (`monster_boss2`), a flying boss with two machine guns and rockets.
///
/// ```swift
/// Hornet.spawn(number, world: &world, engine: &engine)
/// ```
enum Hornet: Monster {
    static let abilities: MonsterAbilities = [.shoots, .searches]

    /// The files of the hornet's sounds.
    private enum Sound {
        /// It is hurt more than a little.
        static let pain1 = "bosshovr/bhvpain1.wav"

        /// It is hurt badly.
        static let pain2 = "bosshovr/bhvpain2.wav"

        /// It is hurt a little.
        static let pain3 = "bosshovr/bhvpain3.wav"

        /// It dies.
        static let death = "bosshovr/bhvdeth1.wav"

        /// It searches.
        static let search = "bosshovr/bhvunqv1.wav"

        /// The sounds that its functions play, in id's order.
        static let all = [pain1, pain2, pain3, death, search]

        /// The hum with which it flies, which is heard all the time.
        static let engine = "bosshovr/bhvengn1.wav"
    }

    /// Makes an entity a hornet (`SP_monster_boss2`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        engine[number].state.sound = engine.soundIndex(named: Sound.engine)
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/boss2/tris.md2"),
            box: BoundingBox(from: SIMD3(-56, -56, 0), to: SIMD3(56, 56, 80)), health: 2000, gibHealth: -200,
            mass: 1000, motion: .flies)
        world[number].flags.insert(.ignoresLasers)
        begin(number, as: .hornet, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .attackWithGuns: begin(.attackWithGuns, by: number, world: &world)
        case .fireMachineGuns:
            try fireMachineGun(.boss2MachineGunLeft, by: number, world: &world, engine: &engine)
            try fireMachineGun(.boss2MachineGunRight, by: number, world: &world, engine: &engine)
        case .attackWithGunsAgain: fireGunsAgain(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .fireRocket: try fireRockets(number, world: &world, engine: &engine)
        case .explode: try world.explodeBoss(number, in: &engine)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-56, -56, 0), to: SIMD3(56, 56, 80))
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

    static func search(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard Double(world.random.unitValue()) < 0.5 else { return }
        engine.play(Sound.search, of: number, on: .voice, attenuation: 0)
    }

    // MARK: Fighting

    static func decideAttack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        guard let enemy = engine.entity(world[number].enemy) else { return false }
        if world[enemy].health > 0 {
            // Windows don't stop its shots from counting as clear.
            let hit = GameWorld.trace(
                from: world.eyes(of: number, in: engine), to: world.eyes(of: enemy, in: engine), passing: number,
                [.solid, .monster, .slime, .lava], in: &engine)
            guard hit.entity == enemy else { return false }
        }
        let distance = world.distanceClass(from: number, to: enemy, in: engine)
        world[number].idealYaw = (engine[enemy].state.origin - engine[number].state.origin).yaw
        if distance == .melee {
            world[number].monster.attackStyle = .missile
            return true
        }
        guard world.level.time >= world[number].monster.nextAttack, distance != .far else { return false }
        let chance: Float = world[number].monster.flags.contains(.standsGround) ? 0.4 : 0.8
        if world.random.unitValue() < chance {
            world[number].monster.attackStyle = .missile
            world[number].monster.nextAttack = world.level.time + 2 * world.random.unitValue()
            return true
        }
        if world[number].flags.contains(.flies) {
            world[number].monster.attackStyle = Double(world.random.unitValue()) < 0.3 ? .sliding : .straight
        }
        return false
    }

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let range = (engine[enemy].state.origin - engine[number].state.origin).length
        let usesGuns = range <= 125 || Double(world.random.unitValue()) <= 0.6
        begin(usesGuns ? .aimGuns : .attackRocket, by: number, world: &world)
    }

    /// Lets a hornet go on firing its guns while its enemy is in front, or lower them (`boss2_reattack_mg`).
    ///
    /// - Parameters:
    ///   - number: The hornet.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func fireGunsAgain(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) {
        if let enemy = engine.entity(world[number].enemy),
            world.isInFront(engine[enemy].state.origin, of: number, in: engine),
            Double(world.random.unitValue()) <= 0.7
        {
            begin(.attackWithGuns, by: number, world: &world)
            return
        }
        begin(.lowerGuns, by: number, world: &world)
    }

    /// Fires a bullet of one gun, at where the enemy was a moment ago (`boss2_firebullet_left` and its twin).
    ///
    /// - Parameters:
    ///   - gun: Which of the two guns.
    ///   - number: The hornet.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fireMachineGun(
        _ gun: MonsterWeapon, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let flash = gun.flashes[0]
        let muzzle = world.muzzle(flash, of: number, in: engine)
        var target = engine[enemy].state.origin + Float(-0.2) * world[enemy].velocity
        target.z += Float(world[enemy].viewHeight)
        var direction = target - muzzle.start
        direction.normalize()
        try world.fire(
            .bullet(damage: 6, knockback: 4), from: number, at: muzzle.start, along: direction, flash: flash,
            in: &engine)
    }

    /// Fires four rockets at once at the enemy's eyes (`Boss2Rocket`).
    ///
    /// - Parameters:
    ///   - number: The hornet.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fireRockets(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        // id looks in the hornet's directions once, before the first rocket.
        let axes = AngleAxes(angles: engine[number].state.angles)
        for flash in MonsterWeapon.boss2Rocket.flashes {
            let start = engine[number].state.origin.projected(by: flash.offset, along: axes)
            var direction = world.eyes(of: enemy, in: engine) - start
            direction.normalize()
            try world.fire(
                .rocket(damage: 50, speed: 500), from: number, at: start, along: direction, flash: flash,
                in: &engine)
        }
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number) else { return }
        let (sound, move): (String, Move) =
            damage < 10
            ? (Sound.pain3, .painLight) : damage < 30 ? (Sound.pain1, .painLight) : (Sound.pain2, .painHeavy)
        engine.play(sound, of: number, on: .voice, attenuation: 0)
        begin(move, by: number, world: &world)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.death, of: number, on: .voice, attenuation: 0)
        world[number].life = .dead
        world[number].vulnerability = .none
        world[number].count = 0
        begin(.death, by: number, world: &world)
    }
}
