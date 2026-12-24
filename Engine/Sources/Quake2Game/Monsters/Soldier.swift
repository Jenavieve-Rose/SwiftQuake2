// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_soldier.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the three guards: with a blaster (`monster_soldier_light`), with a shotgun (`monster_soldier`)
/// and with a machine gun (`monster_soldier_ss`).
///
/// As in id's code, the skin says which of them a guard is: 0 and 1 the blaster, 2 and 3 the shotgun, 4 and 5 the
/// machine gun. The odd skin of each pair shows wounds.
///
/// ```swift
/// Soldier.spawn(number, as: .shotgun, world: &world, engine: &engine)
/// ```
enum Soldier: Monster {
    static let abilities: MonsterAbilities = .shoots

    /// Which of the three guards a map asks for.
    ///
    /// ```swift
    /// Soldier.spawn(number, as: .machineGun, world: &world, engine: &engine)
    /// ```
    enum Kind {
        /// The guard with a blaster.
        case light

        /// The guard with a shotgun.
        case shotgun

        /// The guard with a machine gun.
        case machineGun

        /// The skin that the guard begins with.
        var skin: UInt32 {
            switch self {
            case .light: 0
            case .shotgun: 2
            case .machineGun: 4
            }
        }

        /// How much health the guard begins with.
        var health: Int32 {
            switch self {
            case .light: 20
            case .shotgun: 30
            case .machineGun: 40
            }
        }

        /// The files of the sounds that only this guard registers, in id's order.
        var sounds: [String] {
            switch self {
            case .light: [Sound.painLight, Sound.deathLight, "misc/lasfly.wav", "soldier/solatck2.wav"]
            case .shotgun: [Sound.pain, Sound.death, "soldier/solatck1.wav"]
            case .machineGun: [Sound.painMachineGun, Sound.deathMachineGun, "soldier/solatck3.wav"]
            }
        }
    }

    /// The files of the guards' sounds.
    private enum Sound {
        /// A guard stands about.
        static let idle = "soldier/solidle1.wav"

        /// A guard sees a player, the first way.
        static let sight1 = "soldier/solsght1.wav"

        /// A guard sees a player, the other way.
        static let sight2 = "soldier/solsrch1.wav"

        /// A guard cocks his gun.
        static let cock = "infantry/infatck3.wav"

        /// The guard with a blaster is hurt.
        static let painLight = "soldier/solpain2.wav"

        /// The guard with a shotgun is hurt.
        static let pain = "soldier/solpain1.wav"

        /// The guard with a machine gun is hurt.
        static let painMachineGun = "soldier/solpain3.wav"

        /// The guard with a blaster dies.
        static let deathLight = "soldier/soldeth2.wav"

        /// The guard with a shotgun dies.
        static let death = "soldier/soldeth1.wav"

        /// The guard with a machine gun dies.
        static let deathMachineGun = "soldier/soldeth3.wav"
    }

    /// The pieces of a guard who is torn apart.
    private static let pieces = MonsterPieces(
        [MonsterPieces.Piece("sm_meat", count: 3), MonsterPieces.Piece("chest")], head: MonsterPieces.Piece("head2"))

    /// Makes an entity a guard (`SP_monster_soldier_light`, `SP_monster_soldier`, `SP_monster_soldier_ss`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: Which guard it becomes.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(
        _ number: EntityNumber, as kind: Kind, world: inout GameWorld, engine: inout some GameEngine
    ) {
        let model = engine.modelIndex(named: "models/monsters/soldier/tris.md2")
        for sound in [Sound.idle, Sound.sight1, Sound.sight2, Sound.cock] { _ = engine.soundIndex(named: sound) }
        if kind == .light { _ = engine.modelIndex(named: "models/objects/laser/tris.md2") }
        for sound in kind.sounds { _ = engine.soundIndex(named: sound) }
        let body = MonsterBody(
            model: model, box: BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32)), health: kind.health,
            gibHealth: -30, mass: 100)
        // id lets him stand before it starts him, so this number comes first.
        let move: Move = Double(world.random.unitValue()) < 0.8 ? .stand1 : .stand3
        begin(number, as: .soldier, body, with: move, world: &world, engine: &engine)
        engine[number].state.skin = kind.skin
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .idle: beHeard(number, world: &world, engine: &engine)
        case .stand: try stand(number, world: &world, engine: &engine)
        case .cock: cock(number, engine: &engine)
        case .walk1Random: walkOn(number, world: &world)
        case .run: try run(number, world: &world, engine: &engine)
        case .fire1: try fire(0, by: number, world: &world, engine: &engine)
        case .fire2: try fire(1, by: number, world: &world, engine: &engine)
        case .fire3:
            world.duck(number, in: &engine)
            try fire(2, by: number, world: &world, engine: &engine)
        case .fire4: try fire(3, by: number, world: &world, engine: &engine)
        case .fire6: try fire(5, by: number, world: &world, engine: &engine)
        case .fire7: try fire(6, by: number, world: &world, engine: &engine)
        case .fire8: try fire(7, by: number, world: &world, engine: &engine)
        case .attack1Refire1: refireSlowly(number, to: Picture.attak102, else: Picture.attak110, &world, &engine)
        case .attack1Refire2: refireQuickly(number, to: Picture.attak102, &world, &engine)
        case .attack2Refire1: refireSlowly(number, to: Picture.attak204, else: Picture.attak216, &world, &engine)
        case .attack2Refire2: refireQuickly(number, to: Picture.attak204, &world, &engine)
        case .attack3Refire: stayDown(number, world: &world)
        case .attack6Refire: runOn(number, world: &world, engine: &engine)
        case .duckDown: world.duck(number, in: &engine)
        case .duckHold: world.holdUntilPauseEnds(number)
        case .duckUp: world.standUp(number, in: &engine)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
            world.lieDead(number, box: box, in: &engine)
        }
    }

    // MARK: Getting about

    static func stand(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let isFirst = move(of: number, world: world) == .stand3 || Double(world.random.unitValue()) < 0.8
        begin(isFirst ? .stand1 : .stand3, by: number, world: &world)
    }

    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(Double(world.random.unitValue()) < 0.5 ? .walk1 : .walk2, by: number, world: &world)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard !world[number].monster.flags.contains(.standsGround) else {
            return begin(.stand1, by: number, world: &world)
        }
        switch move(of: number, world: world) {
        case .walk1, .walk2, .startRun: begin(.run, by: number, world: &world)
        default: begin(.startRun, by: number, world: &world)
        }
    }

    /// Lets a standing guard be heard now and then (`soldier_idle`).
    ///
    /// - Parameters:
    ///   - number: The guard.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func beHeard(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        guard Double(world.random.unitValue()) > 0.8 else { return }
        engine.play(Sound.idle, of: number, on: .voice, attenuation: 2)
    }

    /// Cocks the gun, quietly while he stands about (`soldier_cock`).
    ///
    /// - Parameters:
    ///   - number: The guard.
    ///   - engine: What the game can ask of the server.
    private static func cock(_ number: EntityNumber, engine: inout some GameEngine) {
        let isStanding = engine[number].state.frame == Picture.stand322
        engine.play(Sound.cock, of: number, on: .weapon, attenuation: isStanding ? 2 : 1)
    }

    /// Lets the long walk begin again, most of the time (`soldier_walk1_random`).
    ///
    /// - Parameters:
    ///   - number: The guard.
    ///   - world: The game's state.
    private static func walkOn(_ number: EntityNumber, world: inout GameWorld) {
        if Double(world.random.unitValue()) > 0.1 { world[number].monster.nextFrame = Picture.walk101 }
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health < world[number].maximumHealth / 2 { engine[number].state.skin |= 1 }
        let isThrown = world[number].velocity.z > 100
        guard world.feelsPainNow(number) else {
            let flinches: [Move] = [.pain1, .pain2, .pain3]
            if isThrown, let move = move(of: number, world: world), flinches.contains(move) {
                begin(.pain4, by: number, world: &world)
            }
            return
        }
        let sound =
            switch engine[number].state.skin | 1 {
            case 1: Sound.painLight
            case 3: Sound.pain
            default: Sound.painMachineGun
            }
        engine.play(sound, of: number, on: .voice)
        if isThrown { return begin(.pain4, by: number, world: &world) }
        guard engine.value(of: "skill") != 3 else { return }
        let choice = Double(world.random.unitValue())
        begin(choice < 0.33 ? .pain1 : choice < 0.66 ? .pain2 : .pain3, by: number, world: &world)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health <= world[number].gibHealth {
            return try world.tearApart(number, into: pieces, damage: damage, in: &engine)
        }
        guard world.beginsToDie(number) else { return }
        engine[number].state.skin |= 1
        let sound =
            switch engine[number].state.skin {
            case 1: Sound.deathLight
            case 3: Sound.death
            default: Sound.deathMachineGun
            }
        engine.play(sound, of: number, on: .voice)
        let eyes = engine[number].state.origin.z + Float(world[number].viewHeight)
        // A hit at the height of his eyes is a shot in the head.
        if abs(eyes - hit.point.z) <= 4 { return begin(.death3, by: number, world: &world) }
        let falls: [Move] = [.death1, .death2, .death4, .death5, .death6]
        begin(falls[Int(world.random.next() % 5)], by: number, world: &world)
    }
}
