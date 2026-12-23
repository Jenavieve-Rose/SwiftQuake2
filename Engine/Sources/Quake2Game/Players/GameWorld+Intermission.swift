// SPDX-License-Identifier: GPL-2.0-or-later
// MoveClientToIntermission and the second half of BeginIntermission of id's game/p_hud.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets all dead players come back before a level ends.
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func reviveDeadPlayers(in engine: inout some GameEngine) throws(EngineError) {
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse, self[player].health <= 0 else { continue }
            try respawn(player, in: &engine)
        }
    }

    /// Shows all players the scores from one of the map's viewpoints.
    ///
    /// - Parameter engine: What the game can ask of the server.
    mutating func showIntermission(in engine: inout some GameEngine) {
        if let place = intermissionPlace(in: engine) {
            level.intermissionOrigin = engine[place].state.origin
            level.intermissionAngles = engine[place].state.angles
        }
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse else { continue }
            moveToIntermission(player, in: &engine)
        }
    }

    /// Chooses the place from which the players look at the level between two maps.
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Returns: One of up to four viewpoints, or a place where players start if there are none.
    private mutating func intermissionPlace(in engine: borrowing some GameEngine) -> EntityNumber? {
        let name = "info_player_intermission"
        guard var place = entity(ofClass: name, after: nil, in: engine) else {
            if let start = entity(ofClass: "info_player_start", after: nil, in: engine) { return start }
            return entity(ofClass: "info_player_deathmatch", after: nil, in: engine)
        }
        for _ in 0..<(random.next() & 3) {
            if let next = entity(ofClass: name, after: place, in: engine) {
                place = next
            } else if let first = entity(ofClass: name, after: nil, in: engine) {
                place = first
            }
        }
        return place
    }

    /// Takes a player out of the level to look at the scores (`MoveClientToIntermission`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func moveToIntermission(_ player: EntityNumber, in engine: inout some GameEngine) {
        let showsScores = engine.isDeathmatch || engine.isCooperative
        if showsScores { self[player: player]?.panels.insert(.scores) }
        engine[player].state.origin = level.intermissionOrigin
        if var state = engine[player: player]?.state {
            state.movement.origin = Self.eighths(level.intermissionOrigin)
            state.viewAngles = level.intermissionAngles
            state.movement.kind = .frozen
            state.gunModel = .none
            state.blend.w = 0
            state.viewFlags.remove(.underWater)
            engine[player: player]?.state = state
        }
        endPowerUps(of: player)
        self[player: player]?.weaponry.grenadeBlewUp = false
        self[player: player]?.weaponry.grenadeTime = 0
        self[player].viewHeight = 0
        engine[player].state.model = .none
        engine[player].state.model2 = .none
        engine[player].state.model3 = .none
        engine[player].state.effects = []
        engine[player].state.sound = .none
        engine[player].solidity = .none
        engine.link(player)
        if showsScores { sendScoreboard(to: player, killer: nil, isReliable: true, in: &engine) }
    }

    /// Ends all power-ups of a player.
    ///
    /// - Parameter player: The player.
    mutating func endPowerUps(of player: EntityNumber) {
        self[player: player]?.quadEnd = 0
        self[player: player]?.invulnerabilityEnd = 0
        self[player: player]?.breatherEnd = 0
        self[player: player]?.environmentSuitEnd = 0
    }
}
