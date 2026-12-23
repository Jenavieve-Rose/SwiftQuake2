// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Collision
import Quake2Foundation
import Quake2Game
import Quake2Networking

extension ScriptedGame {
    // MARK: Messages

    /// Finds a random player.
    ///
    /// - Parameter engine: The engine.
    /// - Returns: The player, or `nil` if nobody has the place.
    private mutating func someone(in engine: inout some GameEngine) -> EntityNumber? {
        let number = Self.entity(1 + below(players.count))
        return engine[number].isInUse ? number : nil
    }

    /// Starts a random sound.
    ///
    /// - Parameter engine: The engine.
    private mutating func makeSound(in engine: inout some GameEngine) {
        let entity = Self.entity(below(engine.entityCount))
        let channel = SoundChannel(rawValue: Int32(below(32)))
        let sound = sounds[below(4)]
        let isPlaced = below(4) == 0
        var request = SoundRequest(sound, of: entity, on: channel)
        request.volume = [1, 0.5, 0.25, 3][below(4)]
        request.attenuation = [0, 1, 2, 3, 4, 1.5][below(6)]
        request.delay = [0, 0, 0.1, 0.255][below(4)]
        if isPlaced { request.origin = somewhere(500) }
        engine.play(request)
    }

    /// Sends a random message.
    ///
    /// - Parameter engine: The engine.
    mutating func sendMessage(in engine: inout some GameEngine) {
        let kind = below(10)
        let point = somewhere(500)
        switch kind {
        case 0, 1:
            let to = below(6)
            var effect = TemporaryEntity(kind == 0 ? .explosion1 : .gunshot)
            effect.position = point
            if kind == 1 { effect.direction = spreadVector(1) }
            let audience: [Audience] = [.everyone, .withinHearing(of: point), .withinSight(of: point)]
            engine.send(.temporaryEntity(effect), to: audience[to % 3], isReliable: to >= 3)
        case 2:
            var laser = TemporaryEntity(.bfgLaser)
            laser.position = point
            laser.end = somewhere(500)
            engine.send(.temporaryEntity(laser), to: .withinHearing(of: laser.end), isReliable: false)
        case 3, 4: makeSound(in: &engine)
        case 5:
            let style = UInt8(below(8))
            let lights = ["m", "a", "mmnmmommommnonmmonqnmmo", "abcdefghijklmnopqrstuvwxyzyxwvutsrqponmlkjihgfedcba"]
            engine.setConfigString(.lightStyle(style), to: lights[below(4)])
        case 6: engine.broadcast("frame \(frame)\n", level: PrintLevel(rawValue: UInt8(below(4))))
        case 7:
            let player = someone(in: &engine)
            let level = PrintLevel(rawValue: UInt8(below(4)))
            if let player { engine.print("for \(players[player.index - 1].name)\n", to: player, level: level) }
        case 8:
            guard let player = someone(in: &engine) else { return }
            engine.send(.centerPrint("center \(frame)"), toPlayer: player, isReliable: true)
        default:
            let player = someone(in: &engine)
            let isReliable = below(2) != 0
            let layout = "xv 32 yv \(frame % 200) string2 \"layout\""
            if let player { engine.send(.layout(layout), toPlayer: player, isReliable: isReliable) }
        }
    }

    /// Asks the engine what can be noticed from where.
    ///
    /// - Parameter engine: The engine.
    mutating func lookAround(in engine: inout some GameEngine) {
        let from = somewhere(400)
        let to = somewhere(400)
        let first = below(areas)
        let second = below(areas)
        noticed = noticed * 3 & 0xFFF
        noticed += engine.isNoticeable(from, from: to, by: .sight) ? 1 : 0
        noticed += engine.isNoticeable(from, from: to, by: .hearing) ? 2 : 0
        noticed += engine.areConnected(first, second) ? 4 : 0
        noticed += engine.contents(at: from).contains(.solid) ? 8 : 0
    }

    // MARK: Players

    /// Changes what a player's screen shows.
    ///
    /// - Parameters:
    ///   - index: The player.
    ///   - engine: The engine.
    mutating func update(_ index: Int, in engine: inout some GameEngine) {
        let number = Self.entity(index + 1)
        guard engine[number].isInUse, var player = engine[player: number] else { return }
        player.state.statistics[1] = Int16(100 - frame % 50)
        player.state.statistics[5] = Int16(truncatingIfNeeded: noticed)
        player.state.statistics[6] = Int16(truncatingIfNeeded: players[index].items)
        player.state.statistics[14] = Int16(truncatingIfNeeded: players[index].score)
        if below(4) == 0 { player.state.kickAngles = spreadVector(40) }
        let part = below(4)
        player.state.blend[part] = Float(below(100)) / 100
        player.state.gunModel = models[below(3)]
        player.state.gunFrame = UInt8(frame & 63)
        player.state.gunOffset = spreadVector(3)
        player.state.viewFlags = below(10) == 0 ? .underWater : []
        engine[player: number] = player
        engine[number].state.frame = UInt16(frame % 40)
    }

    mutating func move(
        _ player: EntityNumber, by command: UserCommand, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard var shared = engine[player: player] else { return }
        let index = player.index - 1
        let state = shared.state.movement
        let wasMoved = players[index].last != state
        let result = engine.run(PlayerMove(of: player, from: state, by: command, wasMoved: wasMoved))
        shared.state.movement = result.state
        players[index].last = result.state
        engine[player].state.origin = SIMD3<Float>(result.state.origin) * 0.125
        engine[player].box = result.box
        shared.state.viewAngles = result.viewAngles
        shared.state.viewOffset.z = result.viewHeight
        engine[player].state.angles.y = result.viewAngles.y
        shared.state.statistics[7] = Int16(result.ground.map { $0.index + 1 } ?? 0)
        shared.state.statistics[8] = Int16(result.liquidDepth * 100 + (result.liquid.isEmpty ? 0 : 1))
        engine[player: player] = shared
        engine.link(player)
        for touch in 0..<result.touched.count where result.touched[touch] != .world { players[index].score += 1 }
        let box = engine[player].absoluteBox
        players[index].items += Int32(engine.entities(in: box, of: .trigger, limit: 1024).count)
        if command.buttons & 1 != 0, players[index].held & 1 == 0 { fire(player, in: &engine) }
        players[index].held = command.buttons
    }

    /// Lets a player fire a rocket.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: The engine.
    private mutating func fire(_ player: EntityNumber, in engine: inout some GameEngine) {
        let x = Float(below(3) - 1)
        let y = Float(below(3) - 1)
        engine.play(SoundRequest(sounds[2], of: player, on: .weapon))
        let free = (0..<Self.rocketCount).first { !engine[crowd(Self.crowdCount + $0)].isInUse }
        guard let free else { return }
        let rocket = crowd(Self.crowdCount + free)
        engine[rocket].isInUse = true
        engine[rocket].solidity = .box
        engine[rocket].owner = engine.reference(to: player)
        engine[rocket].state.model = models[1]
        engine[rocket].state.effects = .rocket
        engine[rocket].state.origin = engine[player].state.origin
        heading[free] = SIMD3(x, y, 0)
        life[free] = 10
        engine.link(rocket)
    }
}
