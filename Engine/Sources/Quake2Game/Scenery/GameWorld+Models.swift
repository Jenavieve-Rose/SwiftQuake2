// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of the models that stand in the maps, misc_deadsoldier, monster_commander_body and misc_gib_ in id's
// game/g_misc.c.
import Quake2Foundation
import Quake2Networking

/// A model that stands in a map: how it looks and how big it is.
struct SceneryModel: Sendable {
    /// The name of its model.
    let model: String

    /// Its box.
    let box: BoundingBox

    /// Whether players walk against it.
    var isSolid = true

    /// The big ship that stands on the ground (`misc_bigviper`).
    static let bigViper = SceneryModel(
        model: "models/ships/bigviper/tris.md2",
        box: BoundingBox(from: SIMD3(-176, -120, -24), to: SIMD3(176, 120, 72)))

    /// The dish that turns when it is set off (`misc_satellite_dish`).
    static let satelliteDish = SceneryModel(
        model: "models/objects/satellite/tris.md2", box: BoundingBox(from: SIMD3(-64, -64, 0), to: SIMD3(64, 64, 128)))

    /// A lamp of the mines (`light_mine1`).
    static let mineLight = SceneryModel(model: "models/objects/minelite/light1/tris.md2", box: .point)

    /// Another lamp of the mines (`light_mine2`).
    static let secondMineLight = SceneryModel(model: "models/objects/minelite/light2/tris.md2", box: .point)

    /// The black hole (`misc_blackhole`).
    static let blackHole = SceneryModel(
        model: "models/objects/black/tris.md2", box: BoundingBox(from: SIMD3(-64, -64, 0), to: SIMD3(64, 64, 8)),
        isSolid: false)

    /// The hidden tank (`misc_eastertank`).
    static let easterTank = SceneryModel(
        model: "models/monsters/tank/tris.md2", box: BoundingBox(from: SIMD3(-32, -32, -16), to: SIMD3(32, 32, 32)))

    /// The hidden Iron Maiden (`misc_easterchick`).
    static let easterChick = SceneryModel(
        model: "models/monsters/bitch/tris.md2", box: BoundingBox(from: SIMD3(-32, -32, 0), to: SIMD3(32, 32, 32)))

    /// The banner (`misc_banner`).
    static let banner = SceneryModel(model: "models/objects/banner/tris.md2", box: .point, isSolid: false)

    /// The dead soldier (`misc_deadsoldier`).
    static let deadSoldier = SceneryModel(
        model: "models/deadbods/dude/tris.md2", box: BoundingBox(from: SIMD3(-16, -16, 0), to: SIMD3(16, 16, 16)))

    /// The body of the Tank Commander (`monster_commander_body`).
    static let commanderBody = SceneryModel(
        model: "models/monsters/commandr/tris.md2",
        box: BoundingBox(from: SIMD3(-32, -32, 0), to: SIMD3(32, 32, 48)))
}

extension GameWorld {
    /// Places a model in the map.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - scenery: The model.
    ///   - engine: What the game can ask of the server.
    mutating func place(_ number: EntityNumber, _ scenery: SceneryModel, in engine: inout some GameEngine) {
        self[number].movement = .none
        engine[number].solidity = scenery.isSolid ? .box : .none
        engine[number].box = scenery.box
        engine[number].state.model = engine.modelIndex(named: scenery.model)
        engine.link(number)
    }

    // MARK: Models that move

    /// Places a model that shows the same pictures again and again.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - scenery: The model.
    ///   - loop: The pictures.
    ///   - engine: What the game can ask of the server.
    mutating func place(
        _ number: EntityNumber, _ scenery: SceneryModel, _ loop: AnimationLoop, in engine: inout some GameEngine
    ) {
        let isBanner = loop == .banner
        engine[number].state.frame = isBanner ? UInt16(random.next() % 16) : loop.frames.lowerBound
        if loop == .blackHole {
            engine[number].state.renderFlags = .translucent
            self[number].use = .blackHole
        }
        place(number, scenery, in: &engine)
        self[number].think = .animate(loop)
        self[number].nextThink = level.time(after: (isBanner ? 1 : 2) * LevelState.frameTime)
    }

    /// Shows the next picture of a model.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - loop: The pictures.
    ///   - engine: What the game can ask of the server.
    mutating func animate(_ number: EntityNumber, _ loop: AnimationLoop, in engine: inout some GameEngine) {
        let next = engine[number].state.frame &+ 1
        engine[number].state.frame = next < loop.frames.upperBound ? next : loop.frames.lowerBound
        self[number].nextThink = level.time(after: LevelState.frameTime)
    }

    /// Places the model by which id's artists looked at others (`SP_viewthing`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnViewThing(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine.log("viewthing spawned\n")
        let box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
        engine[number].state.renderFlags = .interpolatesOrigin
        place(number, SceneryModel(model: "models/objects/banner/tris.md2", box: box), in: &engine)
        self[number].nextThink = level.time(after: 0.5)
        self[number].think = .viewThing
    }

    /// Begins to turn a satellite dish (`misc_satellite_dish_use`).
    ///
    /// - Parameters:
    ///   - number: The dish.
    ///   - engine: What the game can ask of the server.
    mutating func useSatelliteDish(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].state.frame = 0
        planNextFrame(.satelliteDishTurn, for: number)
    }

    /// Turns a satellite dish a little further (`misc_satellite_dish_think`).
    ///
    /// - Parameters:
    ///   - number: The dish.
    ///   - engine: What the game can ask of the server.
    mutating func turnSatelliteDish(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].state.frame &+= 1
        if engine[number].state.frame < 38 { self[number].nextThink = level.time(after: LevelState.frameTime) }
    }

    // MARK: Bodies

    /// Places the body of the Tank Commander (`SP_monster_commander_body`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnCommanderBody(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].keys.model = SceneryModel.commanderBody.model
        self[number].use = .commanderBody
        self[number].vulnerability = .hurt
        self[number].flags = .godMode
        engine[number].state.renderFlags.insert(.interpolatesOrigin)
        place(number, .commanderBody, in: &engine)
        _ = engine.soundIndex(named: "tank/thud.wav")
        _ = engine.soundIndex(named: "tank/pain.wav")
        self[number].think = .commanderBodyDrop
        self[number].nextThink = level.time(after: 5 * LevelState.frameTime)
    }

    /// Lets the commander's body begin to fall over (`commander_body_use`).
    ///
    /// - Parameters:
    ///   - number: The body.
    ///   - engine: What the game can ask of the server.
    mutating func useCommanderBody(_ number: EntityNumber, in engine: inout some GameEngine) {
        planNextFrame(.commanderBodyFall, for: number)
        engine.play("tank/pain.wav", of: number, on: .body)
    }

    /// Shows the next picture of the falling body (`commander_body_think`).
    ///
    /// - Parameters:
    ///   - number: The body.
    ///   - engine: What the game can ask of the server.
    mutating func fallOver(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].state.frame &+= 1
        let frame = engine[number].state.frame
        self[number].nextThink = frame < 24 ? level.time(after: LevelState.frameTime) : 0
        if frame == 22 { engine.play("tank/thud.wav", of: number, on: .body) }
    }

    /// Places a dead soldier (`SP_misc_deadsoldier`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnDeadSoldier(_ number: EntityNumber, in engine: inout some GameEngine) {
        guard !engine.isDeathmatch else {
            free(number, in: &engine)
            return
        }
        let flags = self[number].spawnFlags
        engine[number].state.frame = UInt16((1...5).first { flags & (1 << $0) != 0 } ?? 0)
        self[number].life = .dead
        self[number].vulnerability = .hurt
        engine[number].flags.formUnion([.monster, .deadMonster])
        self[number].death = .deadSoldier
        self[number].monster.flags.insert(.isFriend)
        place(number, .deadSoldier, in: &engine)
    }

    /// Tears a dead soldier into pieces after enough hits (`misc_deadsoldier_die`).
    ///
    /// - Parameters:
    ///   - number: The soldier.
    ///   - damage: How hard the last hit was.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    mutating func tearDeadSoldier(
        _ number: EntityNumber, damage: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard self[number].health <= -80 else { return }
        engine.play("misc/udeath.wav", of: number, on: .body)
        for _ in 0..<4 {
            try throwGib(
                from: number, "models/objects/gibs/sm_meat/tris.md2", damage: damage, .organic, in: &engine)
        }
        throwHead(of: number, "models/objects/gibs/head2/tris.md2", damage: damage, .organic, in: &engine)
    }

    /// Makes a piece of a body, which spawners throw into the level (`SP_misc_gib_arm` and the others).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - part: Which part: `arm`, `leg` or `head`.
    ///   - engine: What the game can ask of the server.
    mutating func spawnBodyPart(_ number: EntityNumber, _ part: String, in engine: inout some GameEngine) {
        engine.setModel("models/objects/gibs/\(part)/tris.md2", of: number)
        engine[number].solidity = .none
        engine[number].state.effects.insert(.gib)
        self[number].vulnerability = .hurt
        self[number].death = .free
        self[number].movement = .toss
        engine[number].flags.insert(.monster)
        self[number].life = .dead
        self[number].angularVelocity = randomTurn(upTo: 200)
        self[number].think = .free
        self[number].nextThink = level.time + 30
        engine.link(number)
    }
}
