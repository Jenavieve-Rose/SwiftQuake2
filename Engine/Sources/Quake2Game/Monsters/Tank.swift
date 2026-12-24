// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_tank.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of a tank and a tank commander (`monster_tank` and `monster_tank_commander`).
///
/// ```swift
/// Tank.spawn(number, isCommander: false, world: &world, engine: &engine)
/// ```
enum Tank: Monster {
    static let abilities: MonsterAbilities = [.idles, .shoots]

    /// The files of the tank's sounds.
    private enum Sound {
        /// It is hurt.
        static let pain = "tank/tnkpain2.wav"

        /// It falls down dead.
        static let thud = "tank/tnkdeth2.wav"

        /// It stands about.
        static let idle = "tank/tnkidle1.wav"

        /// It dies.
        static let death = "tank/death.wav"

        /// It takes a step.
        static let step = "tank/step.wav"

        /// It winds up a blow.
        static let windUp = "tank/tnkatck4.wav"

        /// Its blow lands.
        static let strike = "tank/tnkatck5.wav"

        /// It sees a player.
        static let sight = "tank/sight1.wav"

        /// All sounds in id's order, with those that no function plays.
        static let all = [
            pain, thud, idle, death, step, windUp, strike, sight, "tank/tnkatck1.wav", "tank/tnkatk2a.wav",
            "tank/tnkatk2b.wav", "tank/tnkatk2c.wav", "tank/tnkatk2d.wav", "tank/tnkatk2e.wav",
            "tank/tnkatck3.wav",
        ]
    }

    /// What is left of a tank.
    private static let pieces = MonsterPieces(
        [
            MonsterPieces.Piece("sm_meat"), MonsterPieces.Piece("sm_metal", .metallic, count: 4),
            MonsterPieces.Piece("chest"),
        ], head: MonsterPieces.Piece("gear", .metallic))

    /// Makes an entity a tank (`SP_monster_tank`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - isCommander: Whether it is a tank commander, who has more health and another skin.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(
        _ number: EntityNumber, isCommander: Bool, world: inout GameWorld, engine: inout some GameEngine
    ) {
        let model = engine.modelIndex(named: "models/monsters/tank/tris.md2")
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: model, box: BoundingBox(from: SIMD3(-32, -32, -16), to: SIMD3(32, 32, 72)),
            health: isCommander ? 1000 : 750, gibHealth: isCommander ? -225 : -200, mass: 500)
        begin(number, as: .tank, body, with: .stand, world: &world, engine: &engine)
        if isCommander { engine[number].state.skin = 2 }
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .footstep: engine.play(Sound.step, of: number, on: .body)
        case .walk: try walk(number, world: &world, engine: &engine)
        case .stand: try stand(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .fireBlaster: try fireBlaster(number, world: &world, engine: &engine)
        case .fireBlasterAgain: fireBlasterAgain(number, world: &world, engine: &engine)
        case .windUp: engine.play(Sound.windUp, of: number, on: .weapon)
        case .strike: engine.play(Sound.strike, of: number, on: .weapon)
        case .recoverFromStrike:
            world[number].enemy = nil
            try run(number, world: &world, engine: &engine)
        case .beginRockets: begin(.attackWithRockets, by: number, world: &world)
        case .fireRocket: try fireRocket(number, world: &world, engine: &engine)
        case .fireRocketAgain: fireRocketAgain(number, world: &world, engine: &engine)
        case .fireMachineGun: try fireMachineGun(number, world: &world, engine: &engine)
        case .thud: engine.play(Sound.thud, of: number, on: .body)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-16, -16, -16), to: SIMD3(16, 16, 0))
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
        if let enemy = engine.entity(world[number].enemy), world.isPlayer(enemy) {
            world[number].monster.flags.insert(.isBrutal)
        } else {
            world[number].monster.flags.remove(.isBrutal)
        }
        guard !world[number].monster.flags.contains(.standsGround) else {
            begin(.stand, by: number, world: &world)
            return
        }
        let current = move(of: number, world: world)
        begin(current == .walk || current == .startRun ? .run : .startRun, by: number, world: &world)
    }

    static func idle(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play(Sound.idle, of: number, on: .voice, attenuation: 2)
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
        if world[number].health < world[number].maximumHealth / 2 { engine[number].state.skin |= 1 }
        guard damage > 10, world.level.time >= world[number].nextPain else { return }
        if damage <= 30, Double(world.random.unitValue()) > 0.2 { return }
        let skill = engine.value(of: "skill")
        if skill >= 2 {
            // In a hard game it doesn't flinch while it fires rockets or its blaster.
            let frame = engine[number].state.frame
            if (Picture.attak301...Picture.attak330).contains(frame) { return }
            if (Picture.attak101...Picture.attak116).contains(frame) { return }
        }
        world[number].nextPain = world.level.time + 3
        engine.play(Sound.pain, of: number, on: .voice)
        guard skill != 3 else { return }
        begin(damage <= 30 ? .pain1 : damage <= 60 ? .pain2 : .pain3, by: number, world: &world)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health <= world[number].gibHealth {
            try world.tearApart(number, into: pieces, damage: damage, in: &engine)
        } else if world[number].life != .dead {
            engine.play(Sound.death, of: number, on: .voice)
            _ = world.beginsToDie(number)
            begin(.death, by: number, world: &world)
        }
    }
}
