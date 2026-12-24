// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Collision
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport

@testable import Quake2Game
@testable import Quake2Server

extension PlayedRun {
    // MARK: Where everyone is

    /// Returns the players who are in the level.
    ///
    /// - Parameter server: The server.
    /// - Returns: Their entities, each with the number of its client.
    func spawnedPlayers(on server: GameServer<BaseGame>) -> [(client: Int, player: EntityNumber)] {
        var found: [(client: Int, player: EntityNumber)] = []
        for (slot, client) in server.engine.clients.enumerated() where client.phase == .spawned {
            guard let player = EntityNumber(slot + 1) else { continue }
            var number = 0
            if case .ipv4(_, _, _, let last) = client.channel.remoteAddress.host { number = Int(last) - 1 }
            found.append((number, player))
        }
        return found
    }

    /// Returns the angles that turn each client to the nearest other player (`aim`).
    ///
    /// - Parameter server: The server.
    /// - Returns: The angles by the clients' numbers.
    func aims(on server: GameServer<BaseGame>) -> [Int: SIMD2<Int16>] {
        let players = spawnedPlayers(on: server)
        let engine = server.engine
        var aims: [Int: SIMD2<Int16>] = [:]
        for (client, player) in players {
            let origin = engine[player].state.origin
            var nearest: (origin: SIMD3<Float>, distance: Float)?
            for (_, other) in players where other != player && engine[other].isInUse {
                let away = engine[other].state.origin - origin
                let distance = away.x * away.x + away.y * away.y + away.z * away.z
                if distance < nearest?.distance ?? .infinity { nearest = (engine[other].state.origin, distance) }
            }
            guard let nearest, let offsets = engine[player: player]?.state.movement.angleOffsets else { continue }
            aims[client] = Self.angles(from: origin, to: nearest.origin) &- SIMD2(offsets.x, offsets.y)
        }
        return aims
    }

    /// Returns the angles that turn a player to a point (`aim_at`), before the server's own turns are taken off.
    ///
    /// - Parameters:
    ///   - origin: Where the player is.
    ///   - point: The point.
    /// - Returns: How far up and how far left the player turns.
    static func angles(from origin: SIMD3<Float>, to point: SIMD3<Float>) -> SIMD2<Int16> {
        let away = SIMD3<Double>(point) - SIMD3<Double>(origin)
        return SIMD2(
            turn(-atan2(away.z, (away.x * away.x + away.y * away.y).squareRoot())), turn(atan2(away.y, away.x)))
    }

    /// Returns an angle as a client sends it.
    ///
    /// - Parameter radians: The angle.
    /// - Returns: The angle in 65,536ths of a turn.
    private static func turn(_ radians: Double) -> Int16 {
        Int16(truncatingIfNeeded: Int32(radians * (32768 / Double.pi)))
    }

    /// Puts a player into the middle of any entity, whose triggers, items and doors then work (`move_someone`).
    ///
    /// - Parameters:
    ///   - players: How many players there are.
    ///   - server: The server.
    ///   - generator: The source of the numbers.
    static func moveSomeone(
        of players: Int, on server: GameServer<some GameModule>, using generator: inout SeededGenerator
    ) {
        let slot = generator.number(below: players)
        let index = 1 + generator.number(below: server.engine.entityCount - 1)
        guard server.engine.clients[slot].phase == .spawned, let player = EntityNumber(slot + 1),
            let place = EntityNumber(index), server.engine[place].isInUse, place != player,
            server.engine[player: player]?.state.movement.kind == .normal
        else { return }
        let box = server.engine[place].absoluteBox
        server.engine[player].state.origin = (box.minimum + box.maximum) * 0.5
    }

    /// Puts a player into water, slime or lava (`drown_someone`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - generator: The source of the numbers.
    func drownSomeone(on server: GameServer<BaseGame>, using generator: inout SeededGenerator) {
        let slot = generator.number(below: players)
        let bounds = server.engine.world.map.models[0].bounds
        for _ in 0..<300 {
            var place = SIMD3<Float>.zero
            for axis in 0..<3 {
                place[axis] = generator.number(from: bounds.minimum[axis], to: bounds.maximum[axis])
            }
            guard !server.engine.contents(at: place).isDisjoint(with: .waterMask) else { continue }
            if server.engine.clients[slot].phase == .spawned, let player = EntityNumber(slot + 1),
                server.engine[player: player]?.state.movement.kind == .normal
            {
                server.engine[player].state.origin = place
            }
            return
        }
    }

    /// Puts the two players of the armoury back onto their places (`face_each_other`).
    ///
    /// - Parameter server: The server.
    func faceEachOther(on server: GameServer<BaseGame>) {
        let places: [SIMD3<Float>] = [SIMD3(-392, 840, -104), SIMD3(-232, 840, -104)]
        for (slot, place) in places.enumerated() where server.engine.clients[slot].phase == .spawned {
            guard let player = EntityNumber(slot + 1) else { continue }
            server.engine[player].state.origin = place
        }
    }
}
