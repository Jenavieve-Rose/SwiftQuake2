// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_insane.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of a prisoner (`misc_insane`), a marine who has gone mad and fights no one.
///
/// What its map chooses decides whether it crawls, hangs on a cross, holds its place or never lies down.
///
/// ```swift
/// Prisoner.spawn(number, world: &world, engine: &engine)
/// ```
enum Prisoner: Monster {
    static let abilities: MonsterAbilities = []

    /// The map's choices for a prisoner, as bits (`spawnflags`).
    private enum Choice {
        /// It crawls.
        static let crawls: Int32 = 4

        /// It hangs on a cross.
        static let isCrucified: Int32 = 8

        /// It holds its place.
        static let standsGround: Int32 = 16

        /// It never lies down.
        static let alwaysStands: Int32 = 32
    }

    /// The files of the prisoner's sounds.
    private enum Sound {
        /// It beats the ground.
        static let fist = "insane/insane11.wav"

        /// It shakes.
        static let shake = "insane/insane5.wav"

        /// It moans.
        static let moan = "insane/insane7.wav"

        /// It screams, in one of eight ways.
        static let screams = [1, 2, 3, 4, 6, 8, 9, 10].map { "insane/insane\($0).wav" }

        /// All sounds that are known from the start, in id's order.
        static let all = [fist, shake, moan] + screams
    }

    /// Makes an entity a prisoner (`SP_misc_insane`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        let flags = world[number].spawnFlags
        let isCrucified = flags & Choice.isCrucified != 0
        var box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
        if isCrucified { box = BoundingBox(from: SIMD3(-16, 0, 0), to: SIMD3(16, 8, 32)) }
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/insane/tris.md2"), box: box, health: 100,
            gibHealth: -50, mass: 300, motion: isCrucified ? .flies : .walks)
        world[number].monster.flags.insert(.isFriend)
        if flags & Choice.standsGround != 0 { world[number].monster.flags.insert(.standsGround) }
        if isCrucified { world[number].flags.insert(.ignoresKnockback) }
        begin(number, as: .prisoner, body, with: .standNormal, world: &world, engine: &engine)
        if !isCrucified { engine[number].state.skin = UInt32(world.random.next() % 3) }
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .checkDown: checkDown(number, world: &world)
        case .stand: try stand(number, world: &world, engine: &engine)
        case .shake: engine.play(Sound.shake, of: number, on: .voice, attenuation: 2)
        case .moan: engine.play(Sound.moan, of: number, on: .voice, attenuation: 2)
        case .fist: engine.play(Sound.fist, of: number, on: .voice, attenuation: 2)
        case .lie: begin(.down, by: number, world: &world)
        case .scream:
            let sound = Sound.screams[Int(world.random.next()) % Sound.screams.count]
            engine.play(sound, of: number, on: .voice, attenuation: 2)
        case .checkUp: checkUp(number, world: &world)
        case .walk: try walk(number, world: &world, engine: &engine)
        case .run: try run(number, world: &world, engine: &engine)
        case .lieDead: lieDead(number, world: &world, engine: &engine)
        case .cross: cross(number, world: &world)
        }
    }

    // MARK: Standing and lying

    static func stand(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let flags = world[number].spawnFlags
        if flags & Choice.isCrucified != 0 {
            begin(.cross, by: number, world: &world)
            world[number].monster.flags.insert(.standsGround)
        } else if flags & Choice.crawls != 0, flags & Choice.standsGround != 0 {
            begin(.down, by: number, world: &world)
        } else {
            let isCalm = Double(world.random.unitValue()) < 0.5
            begin(isCalm ? .standNormal : .standInsane, by: number, world: &world)
        }
    }

    /// Lets a standing prisoner lie down now and then, unless it always stands (`insane_checkdown`).
    ///
    /// - Parameters:
    ///   - number: The prisoner.
    ///   - world: The game's state.
    private static func checkDown(_ number: EntityNumber, world: inout GameWorld) {
        guard world[number].spawnFlags & Choice.alwaysStands == 0, Double(world.random.unitValue()) < 0.3 else {
            return
        }
        let isSlow = Double(world.random.unitValue()) < 0.5
        begin(isSlow ? .lieDown : .jumpDown, by: number, world: &world)
    }

    /// Lets a lying prisoner get up now and then, unless it crawls in its place (`insane_checkup`).
    ///
    /// - Parameters:
    ///   - number: The prisoner.
    ///   - world: The game's state.
    private static func checkUp(_ number: EntityNumber, world: inout GameWorld) {
        let both = Choice.crawls | Choice.standsGround
        guard world[number].spawnFlags & both != both, Double(world.random.unitValue()) < 0.5 else { return }
        begin(.getUp, by: number, world: &world)
    }

    /// Lets a crucified prisoner hang still or struggle (`insane_cross`).
    ///
    /// - Parameters:
    ///   - number: The prisoner.
    ///   - world: The game's state.
    private static func cross(_ number: EntityNumber, world: inout GameWorld) {
        let isStill = Double(world.random.unitValue()) < 0.8
        begin(isStill ? .cross : .struggleCross, by: number, world: &world)
    }

    // MARK: Getting about

    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        move(number, crawling: .crawl, calm: .walkNormal, wild: .walkInsane, world: &world, engine: engine)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        move(number, crawling: .crawlFast, calm: .runNormal, wild: .runInsane, world: &world, engine: engine)
    }

    /// Lets a prisoner get about as its map chooses (`insane_walk` and `insane_run`).
    ///
    /// - Parameters:
    ///   - number: The prisoner.
    ///   - crawling: The move of one that crawls.
    ///   - calm: The one move of one that walks upright.
    ///   - wild: The other.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func move(
        _ number: EntityNumber, crawling: Move, calm: Move, wild: Move, world: inout GameWorld,
        engine: borrowing some GameEngine
    ) {
        let flags = world[number].spawnFlags
        if flags & Choice.standsGround != 0, engine[number].state.frame == Picture.crPain10 {
            begin(.down, by: number, world: &world)
        } else if flags & Choice.crawls != 0 {
            begin(crawling, by: number, world: &world)
        } else {
            let isCalm = Double(world.random.unitValue()) <= 0.5
            begin(isCalm ? calm : wild, by: number, world: &world)
        }
    }

    // MARK: Being hurt

    /// Returns whether a prisoner is in a picture of crawling or lying.
    ///
    /// - Parameter frame: The picture.
    /// - Returns: `true` if it is low on the ground.
    private static func isLow(_ frame: UInt16) -> Bool {
        (Picture.crawl1...Picture.crawl9).contains(frame) || (Picture.stand99...Picture.stand160).contains(frame)
    }

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard world.feelsPainNow(number) else { return }
        let variant = 1 + (world.random.next() & 1)
        let health = world[number].health
        let level = health < 25 ? 25 : health < 50 ? 50 : health < 75 ? 75 : 100
        engine.play("player/male/pain\(level)_\(variant).wav", of: number, on: .voice, attenuation: 2)
        guard engine.value(of: "skill") != 3 else { return }
        if world[number].spawnFlags & Choice.isCrucified != 0 {
            begin(.struggleCross, by: number, world: &world)
        } else {
            begin(isLow(engine[number].state.frame) ? .crawlPain : .standPain, by: number, world: &world)
        }
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health <= world[number].gibHealth {
            try world.tearApart(number, into: .flesh, damage: damage, attenuation: 2, in: &engine)
        } else if world.beginsToDie(number) {
            let variant = (world.random.next() % 4) + 1
            engine.play("player/male/death\(variant).wav", of: number, on: .voice, attenuation: 2)
            if world[number].spawnFlags & Choice.isCrucified != 0 {
                lieDead(number, world: &world, engine: &engine)
            } else {
                begin(isLow(engine[number].state.frame) ? .crawlDeath : .standDeath, by: number, world: &world)
            }
        }
    }

    /// Lets a dead prisoner lie still, or go on hanging on its cross (`insane_dead`).
    ///
    /// - Parameters:
    ///   - number: The prisoner.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func lieDead(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        if world[number].spawnFlags & Choice.isCrucified != 0 {
            world[number].flags.insert(.flies)
        } else {
            engine[number].box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
            world[number].movement = .toss
        }
        engine[number].flags.insert(.deadMonster)
        world[number].nextThink = 0
        engine.link(number)
    }
}
