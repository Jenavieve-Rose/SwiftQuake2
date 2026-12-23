// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking

extension ScriptedGame {
    mutating func spawnEntities(
        ofMap map: String, text: String, spawnPoint: String, in engine: inout some GameEngine
    ) throws(EngineError) {
        for number in (0..<MessageLimits.entityCount).compactMap({ EntityNumber($0) }) {
            engine[number] = SharedEntity(number: number)
        }
        life = Array(repeating: 0, count: Self.rocketCount)
        frame = 0
        noticed = 0
        spot.x = Self.number("spot_x", default: "0", in: &engine)
        spot.y = Self.number("spot_y", default: "0", in: &engine)
        spot.z = Self.number("spot_z", default: "0", in: &engine)
        movers = Int(Self.number("movers", default: "0", in: &engine))
        portals = Int(Self.number("portals", default: "1", in: &engine))
        areas = Int(Self.number("areas", default: "1", in: &engine))
        engine.entityCount = 1 + players.count + movers + Self.crowdCount + Self.rocketCount
        for index in players.indices where engine[player: Self.entity(index + 1)] == nil {
            engine[player: Self.entity(index + 1)] = SharedPlayer()
        }
        engine[.world].isInUse = true
        engine[.world].solidity = .brushModel
        engine[.world].state.model = ModelIndex(rawValue: 1)
        engine.print("\(text.utf8.count) letters of entities, from \"\(spawnPoint)\"\n", to: nil, level: .high)
        engine.setConfigString(.mapName, to: "The \(map)")
        engine.setConfigString(.sky, to: "unit1_")
        engine.setConfigString(.playerLimit, to: "\(players.count)")
        engine.setConfigString(.statusBar, to: Self.statusBar)
        for image in ["i_health", "i_help", "i_health"] { _ = engine.imageIndex(named: image) }
        models = ["models/first/tris.md2", "models/second/tris.md2", "#w_blaster.md2"].map {
            engine.modelIndex(named: $0)
        }
        sounds = ["world/hum.wav", "*pain.wav", "weapons/shot.wav", ""].map { engine.soundIndex(named: $0) }
        for index in 0..<movers {
            let mover = Self.entity(1 + players.count + index)
            engine[mover].isInUse = true
            engine[mover].solidity = .brushModel
            engine.setModel("*\(index + 1)", of: mover)
            engine.link(mover)
        }
        for index in 0..<Self.crowdCount { dress(index, in: &engine) }
    }

    /// A text for the status bar that is longer than one place.
    private static let statusBar =
        "yb -24 xv 0 hnum xv 50 pic 0 if 2 xv 100 anum xv 150 pic 2 endif "
        + "if 4 xv 200 rnum xv 250 pic 4 endif if 6 xv 296 pic 6 endif yb -50 "
        + "if 7 xv 0 pic 7 xv 26 yb -42 stat_string 8 yb -50 endif"

    /// Returns the value of a console variable, which is created if there is none.
    ///
    /// - Parameters:
    ///   - name: The variable.
    ///   - text: Its first value.
    ///   - engine: The engine.
    /// - Returns: The value.
    private static func number(_ name: String, default text: String, in engine: inout some GameEngine) -> Float {
        engine.variables.register(name, default: text, flags: [])
        return engine.variables[name]?.value ?? 0
    }

    // MARK: The crowd

    /// Frees an entity.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: The engine.
    private func release(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine.unlink(number)
        clear(number, in: &engine)
    }

    /// Makes a place as good as new, and ends the references to what was in it.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: The engine.
    private func clear(_ number: EntityNumber, in engine: inout some GameEngine) {
        let generation = engine[number].generation
        engine[number] = SharedEntity(number: number)
        engine[number].generation = generation + 1
    }

    /// Makes one of the crowd anew.
    ///
    /// - Parameters:
    ///   - index: Which one. Its kind follows from it.
    ///   - engine: The engine.
    private mutating func dress(_ index: Int, in engine: inout some GameEngine) {
        let number = crowd(index)
        clear(number, in: &engine)
        var entity = engine[number]
        entity.isInUse = true
        var origin = spreadVector(300)
        origin.z *= 0.25
        entity.state.origin = origin + spot
        entity.state.angles.y = spread(180)
        entity.box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
        entity.solidity = .box
        entity.state.model = models[index % 3]
        switch index % 12 {
        case 1:
            entity.solidity = .trigger
            entity.state.effects = .rotates
        case 2:
            entity.solidity = .none
            entity.state.model = .none
            entity.state.sound = sounds[0]
        case 3:
            entity.solidity = .none
            entity.state.model = ModelIndex(rawValue: 1)
            entity.state.renderFlags = .beam
            entity.state.frame = 4
        case 4:
            entity.flags = .hidden
            entity.state.sound = sounds[1]
        case 5: entity.flags = .monster
        case 6: entity.flags = .deadMonster
        case 7: entity.owner = engine.reference(to: Self.entity(1))
        case 8:
            entity.solidity = .none
            entity.box = BoundingBox(from: SIMD3(repeating: -600), to: SIMD3(repeating: 600))
        case 9:
            entity.state.effects = .quad
            entity.state.model2 = .playerWeapon
            entity.state.skin = 300
        default: break
        }
        engine[number] = entity
        if index % 12 == 10 { engine.setModel("models/late/tris.md2", of: number) }
        engine.link(number)
    }

    /// Changes something about one of the crowd, or brings it back.
    ///
    /// - Parameters:
    ///   - index: Which one.
    ///   - engine: The engine.
    mutating func change(_ index: Int, in engine: inout some GameEngine) {
        let number = crowd(index)
        guard engine[number].isInUse else {
            if below(16) == 0 { dress(index, in: &engine) }
            return
        }
        switch below(12) {
        case 0: if below(4) == 0 { release(number, in: &engine) }
        case 1, 2, 3:
            engine[number].state.origin += spreadVector(24)
            engine.link(number)
        case 4: engine[number].state.frame = UInt16(below(300))
        case 5: engine[number].state.skin = UInt32(below(8) * 9000)
        case 6: engine[number].state.event = EntityEvent(rawValue: UInt8(1 + below(7)))
        case 7: engine[number].state.effects = EntityEffects(rawValue: 1 << UInt32(below(24)))
        case 8: engine[number].state.angles = spreadVector(360)
        case 9: engine[number].state.sound = sounds[below(4)]
        default: break
        }
    }

    /// Lets a rocket fly.
    ///
    /// - Parameters:
    ///   - index: Which one.
    ///   - engine: The engine.
    mutating func runRocket(_ index: Int, in engine: inout some GameEngine) {
        let number = crowd(Self.crowdCount + index)
        guard engine[number].isInUse else { return }
        engine[number].state.origin += 40 * heading[index]
        engine.link(number)
        life[index] -= 1
        if life[index] == 0 { release(number, in: &engine) }
    }
}
