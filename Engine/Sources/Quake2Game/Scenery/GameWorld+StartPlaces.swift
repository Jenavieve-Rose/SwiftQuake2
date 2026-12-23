// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of info_player_start, info_player_deathmatch and info_player_coop in id's game/p_client.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The retail maps whose start places for several players lack the names by which they are found.
    private static let mapsWithUnnamedStarts: Set<String> = [
        "jail2", "jail4", "mine1", "mine2", "mine3", "mine4", "lab", "boss1", "fact3", "biggun", "space", "command",
        "power2", "strike",
    ]

    /// Makes the usual start place (`SP_info_player_start`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnStart(_ number: EntityNumber, in engine: borrowing some GameEngine) {
        guard engine.isCooperative, level.mapName.isEqualIgnoringASCIICase(to: "security") else { return }
        planNextFrame(.addStarts, for: number)
    }

    /// Makes a start place for a deathmatch (`SP_info_player_deathmatch`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnDeathmatchStart(_ number: EntityNumber, in engine: inout some GameEngine) {
        if engine.isDeathmatch {
            spawnTeleporterExit(number, in: &engine)
        } else {
            free(number, in: &engine)
        }
    }

    /// Makes a start place for a co-operative game (`SP_info_player_coop`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnCooperativeStart(_ number: EntityNumber, in engine: inout some GameEngine) {
        if !engine.isCooperative {
            free(number, in: &engine)
        } else if Self.mapsWithUnnamedStarts.contains(where: { $0.isEqualIgnoringASCIICase(to: level.mapName) }) {
            planNextFrame(.nameStart, for: number)
        }
    }

    /// Gives a start place the name of the usual one beside it (`SP_FixCoopSpots`).
    ///
    /// - Parameters:
    ///   - number: The start place.
    ///   - engine: What the game can ask of the server.
    mutating func nameStart(_ number: EntityNumber, in engine: borrowing some GameEngine) {
        var next: EntityNumber?
        while let found = entity(ofClass: "info_player_start", after: next, in: engine) {
            next = found
            guard let name = self[found].keys.name else { continue }
            let way = engine[number].state.origin - engine[found].state.origin
            guard way.length < 384 else { continue }
            if self[number].keys.name?.isEqualIgnoringASCIICase(to: name) != true { self[number].keys.name = name }
            return
        }
    }

    /// Gives the one map without start places for several players three of them (`SP_CreateCoopSpots`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    mutating func addStarts(in engine: inout some GameEngine) throws(EngineError) {
        for x: Float in [188 - 64, 188 + 64, 188 + 128] {
            let start = try spawn(in: &engine)
            self[start].className = "info_player_coop"
            engine[start].state.origin = SIMD3(x, -164, 80)
            self[start].keys.name = "jail3"
            engine[start].state.angles.y = 90
        }
    }
}
