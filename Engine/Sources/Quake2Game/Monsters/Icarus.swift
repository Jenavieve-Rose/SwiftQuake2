// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_hover.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of the icarus (`monster_hover`), which shoots from the air and falls before it explodes.
///
/// ```swift
/// Icarus.spawn(number, world: &world, engine: &engine)
/// ```
enum Icarus: Monster {
    static let abilities: MonsterAbilities = [.searches, .shoots]

    /// The files of the icarus's sounds, in id's order.
    private enum Sound {
        /// It is hurt.
        static let pain1 = "hover/hovpain1.wav"

        /// It is hurt, in the other way.
        static let pain2 = "hover/hovpain2.wav"

        /// It dies.
        static let death1 = "hover/hovdeth1.wav"

        /// It dies, in the other way.
        static let death2 = "hover/hovdeth2.wav"

        /// It sees a player.
        static let sight = "hover/hovsght1.wav"

        /// It looks about.
        static let search1 = "hover/hovsrch1.wav"

        /// It looks about, in the other way.
        static let search2 = "hover/hovsrch2.wav"

        /// A sound that only players' games play.
        static let shot = "hover/hovatck1.wav"

        /// The sound that it always makes.
        static let engine = "hover/hovidle1.wav"

        /// All sounds that are registered before the model.
        static let all = [pain1, pain2, death1, death2, sight, search1, search2, shot]
    }

    /// Makes an entity an icarus (`SP_monster_hover`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        for sound in Sound.all { _ = engine.soundIndex(named: sound) }
        engine[number].state.sound = engine.soundIndex(named: Sound.engine)
        let body = MonsterBody(
            model: engine.modelIndex(named: "models/monsters/hover/tris.md2"),
            box: BoundingBox(from: SIMD3(-24, -24, -24), to: SIMD3(24, 24, 32)), health: 240, gibHealth: -100,
            mass: 150, motion: .flies)
        begin(number, as: .icarus, body, with: .stand, world: &world, engine: &engine)
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .run: try run(number, world: &world, engine: &engine)
        case .lieDead: beginFalling(number, world: &world, engine: &engine)
        case .attack: begin(.attack1, by: number, world: &world)
        case .fireBlaster: try fire(number, world: &world, engine: &engine)
        case .reattack: reattack(number, world: &world, engine: &engine)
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
        let sound = Double(world.random.unitValue()) < 0.5 ? Sound.search1 : Sound.search2
        engine.play(sound, of: number, on: .voice)
    }

    // MARK: Fighting

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.startAttack, by: number, world: &world)
    }

    /// Lets the icarus go on firing while it sees its enemy alive, or stop (`hover_reattack`).
    ///
    /// - Parameters:
    ///   - number: The icarus.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func reattack(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        guard let enemy = engine.entity(world[number].enemy), world[enemy].health > 0,
            world.isVisible(enemy, from: number, in: &engine), Double(world.random.unitValue()) <= 0.6
        else { return begin(.endAttack, by: number, world: &world) }
        begin(.attack1, by: number, world: &world)
    }

    /// Lets the icarus fire a bolt at its enemy (`hover_fire_blaster`).
    ///
    /// - Parameters:
    ///   - number: The icarus.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fire(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let effects: EntityEffects = engine[number].state.frame == Picture.attak104 ? .hyperblaster : []
        let flash = MonsterWeapon.hoverBlaster.flashes[0]
        let start = world.muzzle(flash, of: number, in: engine).start
        let direction = world.eyes(of: enemy, in: engine) - start
        try world.fire(
            .bolt(damage: 1, speed: 1000, effects: effects), from: number, at: start, along: direction, flash: flash,
            in: &engine)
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
        guard damage <= 25 else {
            engine.play(Sound.pain1, of: number, on: .voice)
            return begin(.pain1, by: number, world: &world)
        }
        if Double(world.random.unitValue()) < 0.5 {
            engine.play(Sound.pain1, of: number, on: .voice)
            begin(.pain3, by: number, world: &world)
        } else {
            engine.play(Sound.pain2, of: number, on: .voice)
            begin(.pain2, by: number, world: &world)
        }
    }

    // MARK: Death

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health <= world[number].gibHealth {
            let pieces = MonsterPieces(
                [MonsterPieces.Piece("bone", count: 2), MonsterPieces.Piece("sm_meat", count: 2)],
                head: MonsterPieces.Piece("sm_meat"))
            try world.tearApart(number, into: pieces, damage: damage, in: &engine)
        } else if world.beginsToDie(number) {
            let sound = Double(world.random.unitValue()) < 0.5 ? Sound.death1 : Sound.death2
            engine.play(sound, of: number, on: .voice)
            begin(.death1, by: number, world: &world)
        }
    }

    /// Lets the dead icarus drop to the ground, for at most 15 seconds (`hover_dead`).
    ///
    /// - Parameters:
    ///   - number: The icarus.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    private static func beginFalling(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) {
        engine[number].box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
        world[number].movement = .toss
        engine[number].flags.insert(.deadMonster)
        world.planNextFrame(.icarusFall, for: number)
        world[number].timestamp = world.level.time + 15
        engine.link(number)
    }

    /// Lets the dead icarus explode once it is on the ground or its time is up (`hover_deadthink`).
    ///
    /// - Parameters:
    ///   - number: The icarus.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func fall(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        if engine.entity(world[number].ground) == nil, world.level.time < world[number].timestamp {
            world[number].nextThink = world.level.time(after: LevelState.frameTime)
            return
        }
        world.replaceWithExplosion(number, in: &engine)
    }
}
