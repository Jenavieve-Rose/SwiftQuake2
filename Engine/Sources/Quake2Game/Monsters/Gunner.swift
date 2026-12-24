// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_gunner.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the gunner (`monster_gunner`), who has a machine gun and a launcher for grenades.
///
/// ```swift
/// Gunner.spawn(number, world: &world, engine: &engine)
/// ```
enum Gunner: Monster {
    static let abilities: MonsterAbilities = [.shoots, .searches]

    /// The files of the gunner's sounds.
    private enum Sound {
        /// He dies.
        static let death = "gunner/death1.wav"

        /// He is hurt, the first way.
        static let pain1 = "gunner/gunpain2.wav"

        /// He is hurt, the other way.
        static let pain2 = "gunner/gunpain1.wav"

        /// He stands about.
        static let idle = "gunner/gunidle1.wav"

        /// He brings up his gun.
        static let open = "gunner/gunatck1.wav"

        /// He walks about.
        static let search = "gunner/gunsrch1.wav"

        /// He sees a player.
        static let sight = "gunner/sight1.wav"

        /// All sounds, in id's order. id registers the last two and never plays them.
        static let all = [death, pain1, pain2, idle, open, search, sight, "gunner/gunatck2.wav", "gunner/gunatck3.wav"]
    }

    /// Makes an entity a gunner (`SP_monster_gunner`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/gunner/tris.md2"),
            box: BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32)), health: 175, gibHealth: -70,
            mass: 200)
        begin(number, as: .gunner, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .idleSound: engine.play(Sound.idle, of: number, on: .voice, attenuation: 2)
        case .stand: try stand(number, world: &world, engine: &engine)
        case .fidget: fidget(number, world: &world)
        case .run: try run(number, world: &world, engine: &engine)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
            world.lieDead(number, box: box, in: &engine)
        case .duckDown: try duckDown(number, world: &world, engine: &engine)
        case .duckHold: world.holdUntilPauseEnds(number)
        case .duckUp: world.standUp(number, in: &engine)
        case .openGun: engine.play(Sound.open, of: number, on: .voice, attenuation: 2)
        case .beginFire: begin(.fireChain, by: number, world: &world)
        case .fireBullets: try fireBullet(number, world: &world, engine: &engine)
        case .fireAgain: fireAgain(number, world: &world, engine: &engine)
        case .throwGrenade: try throwGrenade(number, world: &world, engine: &engine)
        }
    }

    // MARK: Getting about

    static func stand(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.stand, by: number, world: &world)
    }

    /// Lets a standing gunner fidget now and then (`gunner_fidget`).
    ///
    /// - Parameters:
    ///   - number: The gunner.
    ///   - world: The game's state.
    private static func fidget(_ number: EntityNumber, world: inout GameWorld) {
        guard !world[number].monster.flags.contains(.standsGround), Double(world.random.unitValue()) <= 0.05 else {
            return
        }
        begin(.fidget, by: number, world: &world)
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
        engine.play(Sound.search, of: number, on: .voice)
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
        guard let enemy = engine.entity(world[number].enemy) else { return }
        var move = Move.attackChain
        if world.distanceClass(from: number, to: enemy, in: engine) != .melee,
            Double(world.random.unitValue()) <= 0.5
        {
            move = .attackGrenade
        }
        begin(move, by: number, world: &world)
    }

    static func dodge(
        _ number: EntityNumber, shotOf attacker: EntityNumber, after time: Float, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {
        guard Double(world.random.unitValue()) <= 0.25 else { return }
        if engine.entity(world[number].enemy) == nil { world[number].enemy = engine.reference(to: attacker) }
        begin(.duck, by: number, world: &world)
    }

    /// Ducks, and in a hard game may throw a grenade on the way down (`gunner_duck_down`).
    ///
    /// - Parameters:
    ///   - number: The gunner.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func duckDown(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard !world[number].monster.flags.contains(.isDucking) else { return }
        if engine.value(of: "skill") >= 2, Double(world.random.unitValue()) > 0.5 {
            try throwGrenade(number, world: &world, engine: &engine)
        }
        world.duck(number, in: &engine)
    }

    /// Fires a bullet at where the enemy was a moment ago (`GunnerFire`).
    ///
    /// - Parameters:
    ///   - number: The gunner.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fireBullet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let flashes = MonsterWeapon.gunnerMachineGun.flashes
        let index = Int(engine[number].state.frame) - Int(Picture.attak216)
        guard flashes.indices.contains(index) else { return }
        let muzzle = world.muzzle(flashes[index], of: number, in: engine)
        var target = engine[enemy].state.origin + -0.2 * world[enemy].velocity
        target.z += Float(world[enemy].viewHeight)
        var direction = target - muzzle.start
        direction.normalize()
        try world.fire(
            .bullet(damage: 3, knockback: 4), from: number, at: muzzle.start, along: direction, flash: flashes[index],
            in: &engine)
    }

    /// Fires a grenade straight ahead (`GunnerGrenade`).
    ///
    /// - Parameters:
    ///   - number: The gunner.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func throwGrenade(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let index =
            switch engine[number].state.frame {
            case Picture.attak105: 0
            case Picture.attak108: 1
            case Picture.attak111: 2
            default: 3
            }
        let flash = MonsterWeapon.gunnerGrenade.flashes[index]
        let muzzle = world.muzzle(flash, of: number, in: engine)
        try world.fire(
            .grenade(damage: 50, speed: 600), from: number, at: muzzle.start, along: muzzle.axes.forward, flash: flash,
            in: &engine)
    }

    /// Goes on firing while the enemy is in sight, or lowers the gun (`gunner_refire_chain`).
    ///
    /// - Parameters:
    ///   - number: The gunner.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func fireAgain(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        var move = Move.endFireChain
        if let enemy = engine.entity(world[number].enemy), world[enemy].health > 0,
            world.isVisible(enemy, from: number, in: &engine), Double(world.random.unitValue()) <= 0.5
        {
            move = .fireChain
        }
        begin(move, by: number, world: &world)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number) else { return }
        engine.play(world.random.next() & 1 != 0 ? Sound.pain1 : Sound.pain2, of: number, on: .voice)
        guard engine.value(of: "skill") != 3 else { return }
        begin(damage <= 10 ? .pain3 : damage <= 25 ? .pain2 : .pain1, by: number, world: &world)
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
