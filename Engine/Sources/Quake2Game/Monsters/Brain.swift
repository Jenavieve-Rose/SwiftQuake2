// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_brain.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the brain (`monster_brain`), which claws and pulls its enemy in with its tentacles.
///
/// ```swift
/// Brain.spawn(number, world: &world, engine: &engine)
/// ```
enum Brain: Monster {
    static let abilities: MonsterAbilities = [.idles, .searches, .hits]

    /// The bit of a brain's spawn flags that says its tentacles have caught the enemy.
    private static let hasCaught: Int32 = 65536

    /// The files of the brain's sounds, in id's order.
    private enum Sound {
        /// It opens its chest.
        static let chestOpen = "brain/brnatck1.wav"

        /// Its tentacles come out, which nothing plays.
        static let tentaclesExtend = "brain/brnatck2.wav"

        /// Its tentacles go back.
        static let tentaclesRetract = "brain/brnatck3.wav"

        /// It dies.
        static let death = "brain/brndeth1.wav"

        /// The first sound of standing about, which nothing plays.
        static let idle1 = "brain/brnidle1.wav"

        /// The second sound of standing about, which nothing plays.
        static let idle2 = "brain/brnidle2.wav"

        /// It stands about.
        static let idle3 = "brain/brnlens1.wav"

        /// It is hurt, one way.
        static let pain1 = "brain/brnpain1.wav"

        /// It is hurt, the other way.
        static let pain2 = "brain/brnpain2.wav"

        /// It sees a player.
        static let sight = "brain/brnsght1.wav"

        /// It walks about.
        static let search = "brain/brnsrch1.wav"

        /// It swings its right claw.
        static let swingRight = "brain/melee1.wav"

        /// It swings its left claw.
        static let swingLeft = "brain/melee2.wav"

        /// A claw hits.
        static let hit = "brain/melee3.wav"

        /// All sounds.
        static let all = [
            chestOpen, tentaclesExtend, tentaclesRetract, death, idle1, idle2, idle3, pain1, pain2, sight, search,
            swingRight, swingLeft, hit,
        ]
    }

    /// Makes an entity a brain (`SP_monster_brain`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/brain/tris.md2"),
            box: BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32)), health: 300, gibHealth: -150,
            mass: 400)
        world[number].monster.powerArmor = .screen
        world[number].monster.powerArmorCharge = 100
        begin(number, as: .brain, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .stand: try stand(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .duckDown: world.duck(number, for: nil, in: &engine)
        case .duckHold: world.holdUntilPauseEnds(number)
        case .duckUp: world.standUp(number, in: &engine)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
            world.lieDead(number, box: box, in: &engine)
        case .swingRight: engine.play(Sound.swingRight, of: number, on: .body)
        case .hitRight: try claw(number, side: engine[number].box.maximum.x, world: &world, engine: &engine)
        case .swingLeft: engine.play(Sound.swingLeft, of: number, on: .body)
        case .hitLeft: try claw(number, side: engine[number].box.minimum.x, world: &world, engine: &engine)
        case .chestOpen: openChest(number, world: &world, engine: &engine)
        case .tentacleAttack: try lash(number, world: &world, engine: &engine)
        case .chestClosed: closeChest(number, world: &world)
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
        engine.play(Sound.idle3, of: number, on: .automatic, attenuation: 2)
        begin(.idle, by: number, world: &world)
    }

    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.walk1, by: number, world: &world)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world[number].monster.powerArmor = .screen
        begin(world[number].monster.flags.contains(.standsGround) ? .stand : .run, by: number, world: &world)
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
        begin(Double(world.random.unitValue()) <= 0.5 ? .attack1 : .attack2, by: number, world: &world)
    }

    static func dodge(
        _ number: EntityNumber, shotOf attacker: EntityNumber, after time: Float, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {
        guard Double(world.random.unitValue()) <= 0.25 else { return }
        if engine.entity(world[number].enemy) == nil { world[number].enemy = engine.reference(to: attacker) }
        world[number].monster.pauseEnd = Float(Double(world.level.time + time) + 0.5)
        begin(.duck, by: number, world: &world)
    }

    /// Strikes with one of the claws (`brain_hit_right` and `brain_hit_left`).
    ///
    /// - Parameters:
    ///   - number: The brain.
    ///   - side: How far to the right of the brain the claw is.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func claw(
        _ number: EntityNumber, side: Float, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let aim = SIMD3(EnemyDistance.reach, side, 8)
        let damage = 15 + world.random.next() % 5
        if try world.strike(by: number, aim, damage: damage, knockback: 40, in: &engine) {
            engine.play(Sound.hit, of: number, on: .weapon)
        }
    }

    /// Opens the chest, which leaves the brain without its power screen (`brain_chest_open`).
    ///
    /// - Parameters:
    ///   - number: The brain.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func openChest(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        world[number].spawnFlags &= ~hasCaught
        world[number].monster.powerArmor = .none
        engine.play(Sound.chestOpen, of: number, on: .body)
    }

    /// Pulls the enemy in with the tentacles (`brain_tentacle_attack`).
    ///
    /// - Parameters:
    ///   - number: The brain.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func lash(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let aim = SIMD3(EnemyDistance.reach, 0, 8)
        let damage = 10 + world.random.next() % 5
        let hits = try world.strike(by: number, aim, damage: damage, knockback: -600, in: &engine)
        if hits, engine.value(of: "skill") > 0 { world[number].spawnFlags |= hasCaught }
        engine.play(Sound.tentaclesRetract, of: number, on: .weapon)
    }

    /// Closes the chest, and claws at an enemy that the tentacles have caught (`brain_chest_closed`).
    ///
    /// - Parameters:
    ///   - number: The brain.
    ///   - world: The game's state.
    private static func closeChest(_ number: EntityNumber, world: inout GameWorld) {
        world[number].monster.powerArmor = .screen
        guard world[number].spawnFlags & hasCaught != 0 else { return }
        world[number].spawnFlags &= ~hasCaught
        begin(.attack1, by: number, world: &world)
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
        engine[number].state.effects = []
        world[number].monster.powerArmor = .none
        if world[number].health <= world[number].gibHealth {
            try world.tearApart(number, into: .flesh, damage: damage, in: &engine)
        } else if world.beginsToDie(number) {
            engine.play(Sound.death, of: number, on: .voice)
            begin(Double(world.random.unitValue()) <= 0.5 ? .death1 : .death2, by: number, world: &world)
        }
    }
}
