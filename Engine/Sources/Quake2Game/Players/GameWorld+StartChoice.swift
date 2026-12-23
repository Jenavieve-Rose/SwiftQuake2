// SPDX-License-Identifier: GPL-2.0-or-later
// SelectSpawnPoint and the functions that it calls, of id's game/p_client.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Chooses where a player comes into the level (`SelectSpawnPoint`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The place, and the angles of the view.
    /// - Throws: `EngineError.drop` if there is no such place.
    mutating func startPlace(
        for player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> (origin: SIMD3<Float>, angles: SIMD3<Float>) {
        var place: EntityNumber?
        if engine.isDeathmatch {
            place = deathmatchStart(in: engine)
        } else if engine.isCooperative {
            place = cooperativeStart(for: player, in: engine)
        }
        guard let place = place ?? singleStart(in: engine) else {
            throw .drop("Couldn't find spawn point \(session.spawnPoint)\n")
        }
        return (engine[place].state.origin + SIMD3(0, 0, 9), engine[place].state.angles)
    }

    /// Returns the start of a game for one, by the name that the last map gave.
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Returns: The place, or `nil` if none has the name.
    private func singleStart(in engine: borrowing some GameEngine) -> EntityNumber? {
        let places = entities(ofClass: "info_player_start", in: engine)
        guard session.spawnPoint.isEmpty else {
            return places.first {
                self[$0].keys.name?.isEqualIgnoringASCIICase(to: session.spawnPoint) == true
            }
        }
        return places.first { self[$0].keys.name == nil } ?? places.first
    }

    /// Returns the start of a player in a co-operative game (`SelectCoopSpawnPoint`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The place, or `nil` for the first player and if there aren't enough.
    private func cooperativeStart(for player: EntityNumber, in engine: borrowing some GameEngine) -> EntityNumber? {
        let index = player.index - 1
        guard index > 0 else { return nil }
        let places = entities(ofClass: "info_player_coop", in: engine).filter {
            (self[$0].keys.name ?? "").isEqualIgnoringASCIICase(to: session.spawnPoint)
        }
        return index <= places.count ? places[index - 1] : nil
    }

    /// Returns the start of a player in a deathmatch (`SelectDeathmatchSpawnPoint`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Returns: The place, or `nil` if the map has none.
    private mutating func deathmatchStart(in engine: borrowing some GameEngine) -> EntityNumber? {
        let places = entities(ofClass: "info_player_deathmatch", in: engine)
        guard !places.isEmpty else { return nil }
        var ranges: [Float] = []
        for place in places { ranges.append(nearestPlayer(to: place, in: engine)) }
        guard engine.deathmatchRules.contains(.farthestStart) else {
            return randomStart(of: places, ranges: ranges)
        }
        // If someone has just come at each of the places, there is no choice but to come at the same.
        var best = 0
        var distance: Float = 0
        for (index, range) in ranges.enumerated() where range > distance {
            best = index
            distance = range
        }
        return places[best]
    }

    /// Chooses a start by chance, but not the two closest to other players (`SelectRandomDeathmatchSpawnPoint`).
    ///
    /// id's code forgot the closest start when it found a closer one, and could then leave out a start that is far from
    /// everyone instead.
    ///
    /// - Parameters:
    ///   - places: The starts, of which there is at least one.
    ///   - ranges: How far each is from the nearest player.
    /// - Returns: The place.
    private mutating func randomStart(of places: [EntityNumber], ranges: [Float]) -> EntityNumber {
        var closest: (index: Int?, range: Float) = (nil, 99999)
        var second: (index: Int?, range: Float) = (nil, 99999)
        for (index, range) in ranges.enumerated() {
            if range < closest.range {
                second = closest
                closest = (index, range)
            } else if range < second.range {
                second = (index, range)
            }
        }
        guard places.count > 2 else { return places[Int(random.next()) % places.count] }
        let choice = Int(random.next()) % (places.count - 2)
        let allowed = places.indices.filter { $0 != closest.index && $0 != second.index }
        return places[allowed[choice]]
    }

    /// Returns how far the nearest living player is from a start (`PlayersRangeFromSpot`).
    ///
    /// - Parameters:
    ///   - place: The start.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The distance, or a very long one if there is no one.
    private func nearestPlayer(to place: EntityNumber, in engine: borrowing some GameEngine) -> Float {
        var nearest: Float = 9_999_999
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse, self[player].health > 0 else { continue }
            nearest = min(nearest, (engine[place].state.origin - engine[player].state.origin).length)
        }
        return nearest
    }

    /// Returns all entities of a class.
    ///
    /// - Parameters:
    ///   - name: The class name.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The entities, in the order of their numbers.
    private func entities(ofClass name: String, in engine: borrowing some GameEngine) -> [EntityNumber] {
        var found: [EntityNumber] = []
        while let next = entity(ofClass: name, after: found.last, in: engine) { found.append(next) }
        return found
    }
}
