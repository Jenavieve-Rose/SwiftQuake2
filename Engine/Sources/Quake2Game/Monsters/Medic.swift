// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_medic.c, but for those that raise the dead.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the medic (`monster_medic`), who brings dead monsters back to life.
///
/// While a medic has the flag ``MonsterFlags/isMedic``, its enemy is the body to which it is going.
///
/// ```swift
/// Medic.spawn(number, world: &world, engine: &engine)
/// ```
enum Medic: Monster {
    static let abilities: MonsterAbilities = [.idles, .searches, .shoots]

    /// The files of the medic's sounds, in id's order.
    enum Sound {
        /// It stands about.
        static let idle = "medic/idle.wav"

        /// It is hurt a little.
        static let pain1 = "medic/medpain1.wav"

        /// It is hurt.
        static let pain2 = "medic/medpain2.wav"

        /// It dies.
        static let death = "medic/meddeth1.wav"

        /// It sees a player.
        static let sight = "medic/medsght1.wav"

        /// It walks about.
        static let search = "medic/medsrch1.wav"

        /// It throws its cable.
        static let hookLaunch = "medic/medatck2.wav"

        /// The cable hits the body.
        static let hookHit = "medic/medatck3.wav"

        /// The cable brings the body back to life.
        static let hookHeal = "medic/medatck4.wav"

        /// It takes the cable back.
        static let hookRetract = "medic/medatck5.wav"

        /// The shot, which the flash plays.
        static let shot = "medic/medatck1.wav"

        /// All sounds.
        static let all = [
            idle, pain1, pain2, death, sight, search, hookLaunch, hookHit, hookHeal, hookRetract, shot,
        ]
    }

    /// Makes an entity a medic (`SP_monster_medic`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/medic/tris.md2"),
            box: BoundingBox(from: SIMD3(-24, -24, -24), to: SIMD3(24, 24, 32)), health: 300, gibHealth: -130,
            mass: 400)
        begin(number, as: .medic, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .idle: try idle(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
            world.lieDead(number, box: box, in: &engine)
        case .duckDown: world.duck(number, in: &engine)
        case .duckHold: world.holdUntilPauseEnds(number)
        case .duckUp: world.standUp(number, in: &engine)
        case .fireBlaster: try fire(number, world: &world, engine: &engine)
        case .goOn: goOn(number, world: &world, engine: &engine)
        case .hookLaunch: engine.play(Sound.hookLaunch, of: number, on: .weapon)
        case .cableAttack: try heal(number, world: &world, engine: &engine)
        case .hookRetract:
            engine.play(Sound.hookRetract, of: number, on: .weapon)
            guard let enemy = engine.entity(world[number].enemy) else { return }
            world[enemy].monster.flags.remove(.isBeingRevived)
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
        if !world[number].monster.flags.contains(.isMedic),
            let patient = findPatient(for: number, world: &world, engine: &engine)
        {
            world[number].oldEnemy = world[number].enemy
            return try goTo(patient, by: number, world: &world, engine: &engine)
        }
        begin(world[number].monster.flags.contains(.standsGround) ? .stand : .run, by: number, world: &world)
    }

    static func idle(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.idle, of: number, on: .voice, attenuation: 2)
        guard let patient = findPatient(for: number, world: &world, engine: &engine) else { return }
        try goTo(patient, by: number, world: &world, engine: &engine)
    }

    static func search(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.search, of: number, on: .voice, attenuation: 2)
        guard engine.entity(world[number].oldEnemy) == nil,
            let patient = findPatient(for: number, world: &world, engine: &engine)
        else { return }
        world[number].oldEnemy = world[number].enemy
        try goTo(patient, by: number, world: &world, engine: &engine)
    }

    // MARK: Fighting

    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.sight, of: number, on: .voice)
    }

    static func dodge(
        _ number: EntityNumber, shotOf attacker: EntityNumber, after time: Float, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {
        guard Double(world.random.unitValue()) <= 0.25 else { return }
        if engine.entity(world[number].enemy) == nil { world[number].enemy = engine.reference(to: attacker) }
        begin(.duck, by: number, world: &world)
    }

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(
            world[number].monster.flags.contains(.isMedic) ? .attackCable : .attackBlaster, by: number, world: &world)
    }

    static func decideAttack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        guard world[number].monster.flags.contains(.isMedic) else {
            return world.decideAttack(of: number, in: &engine)
        }
        try attack(number, world: &world, engine: &engine)
        return true
    }

    /// Lets a medic fire a bolt (`medic_fire_blaster`).
    ///
    /// - Parameters:
    ///   - number: The medic.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fire(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let effects: EntityEffects =
            switch engine[number].state.frame {
            case Picture.attack9, Picture.attack12: .blaster
            case Picture.attack19, Picture.attack22, Picture.attack25, Picture.attack28: .hyperblaster
            default: []
            }
        let flash = MonsterWeapon.medicBlaster.flashes[0]
        let start = world.muzzle(flash, of: number, in: engine).start
        try world.fire(
            .bolt(damage: 2, speed: 1000, effects: effects), from: number, at: start,
            along: world.eyes(of: enemy, in: engine) - start, flash: flash, in: &engine)
    }

    /// Lets a medic that sees its enemy fire faster, almost always (`medic_continue`).
    ///
    /// - Parameters:
    ///   - number: The medic.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func goOn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        guard let enemy = engine.entity(world[number].enemy), world.isVisible(enemy, from: number, in: &engine),
            Double(world.random.unitValue()) <= 0.95
        else { return }
        begin(.attackHyperBlaster, by: number, world: &world)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number), engine.value(of: "skill") != 3 else { return }
        let isLight = Double(world.random.unitValue()) < 0.5
        begin(isLight ? .pain1 : .pain2, by: number, world: &world)
        engine.play(isLight ? Sound.pain1 : Sound.pain2, of: number, on: .voice)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        // Another medic can see to the body now.
        if let patient = engine.entity(world[number].enemy), engine.entity(engine[patient].owner) == number {
            engine[patient].owner = nil
            world[patient].monster.flags.remove(.isBeingRevived)
        }
        if world[number].health <= world[number].gibHealth {
            try world.tearApart(number, into: .flesh, damage: damage, in: &engine)
        } else if world.beginsToDie(number) {
            engine.play(Sound.death, of: number, on: .voice)
            begin(.death, by: number, world: &world)
        }
    }
}
