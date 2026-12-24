// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of target_changelevel in id's game/g_target.c, BeginIntermission of p_hud.c, and
// CreateTargetChangeLevel, EndDMLevel, CheckDMRules and ExitLevel of g_main.c.
import Quake2Commands
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Exits

    /// Makes an exit to another level (`SP_target_changelevel`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnExit(_ number: EntityNumber, in engine: inout some GameEngine) {
        guard let map = self[number].keys.map else {
            let place = engine[number].state.origin.consoleText
            engine.log("target_changelevel with no map at \(place)\n")
            free(number, in: &engine)
            return
        }
        // One exit of a retail map names the wrong place.
        if level.mapName.isEqualIgnoringASCIICase(to: "fact1"), map.isEqualIgnoringASCIICase(to: "fact3") {
            self[number].keys.map = "fact3$secret1"
        }
        self[number].use = .changeLevel
        engine[number].flags = .hidden
    }

    /// Ends the level, unless the rules of a deathmatch forbid it (`use_target_changelevel`).
    ///
    /// - Parameters:
    ///   - number: The exit.
    ///   - other: What set it off, which dies if exits are forbidden.
    ///   - activator: Whoever began it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useExit(
        _ number: EntityNumber, by other: EntityNumber?, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard level.intermissionStart == 0 else { return }
        if !engine.isDeathmatch, !engine.isCooperative, let player = EntityNumber(1), self[player].health <= 0 {
            return
        }
        if engine.isDeathmatch {
            if !engine.deathmatchRules.contains(.allowsExit), let other, other != .world {
                let hit = Hit(
                    from: number, at: engine[other].state.origin, damage: 10 &* self[other].maximumHealth,
                    knockback: 1000, cause: .exit)
                try hurt(other, by: hit, in: &engine)
                return
            }
            if let activator, let player = self[player: activator] {
                engine.broadcast("\(player.belongings.name) exited the level.\n", level: .high)
            }
        }
        let map = self[number].keys.map ?? ""
        if map.contains("*") { session.crossLevelFlags &= ~SessionState.crossTriggerMask }
        try beginIntermission(to: map, in: &engine)
    }

    // MARK: Between levels

    /// Ends the level: shows the players the result, or goes on to the next level at once (`BeginIntermission`).
    ///
    /// The name comes from the map's file and goes into a console command, so one that would run more than that command is
    /// refused (bug B-9.24).
    ///
    /// - Parameters:
    ///   - map: The next map. A `*` in it begins a new unit.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func beginIntermission(to map: String, in engine: inout some GameEngine) throws(EngineError) {
        guard level.intermissionStart == 0 else { return }
        var map = map
        if !map.isMapCommand {
            engine.log("The name of the next map is refused, because it could run commands.\n")
            // A deathmatch has to end all the same, and begins again where it is.
            guard engine.isDeathmatch else { return }
            map = level.mapName
        }
        session.isAutosaved = false
        try reviveDeadPlayers(in: &engine)
        level.intermissionStart = level.time
        level.exitMap = map
        let isNewUnit = map.contains("*")
        guard isNewUnit || engine.isDeathmatch else {
            level.leavesIntermission = true
            return
        }
        if isNewUnit, engine.isCooperative { takeAllKeys(in: engine) }
        level.leavesIntermission = false
        showIntermission(in: &engine)
    }

    /// Takes the keys from all players, who don't need them in the next unit.
    ///
    /// - Parameter engine: What the game can ask of the server.
    private mutating func takeAllKeys(in engine: borrowing some GameEngine) {
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse else { continue }
            for item in items.indices where items[item].flags.contains(.key) {
                self[player: player]?.belongings[item] = 0
            }
        }
    }

    /// Has the server load the next map (`ExitLevel`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func leaveLevel(in engine: inout some GameEngine) throws(EngineError) {
        engine.addCommand("gamemap \"\(level.exitMap ?? "")\"\n")
        level.exitMap = nil
        level.leavesIntermission = false
        level.intermissionStart = 0
        try endPlayerFrames(in: &engine)
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse,
                let maximum = self[player: player]?.belongings.maximumHealth
            else { continue }
            self[player].health = min(self[player].health, maximum)
        }
    }

    // MARK: The end of a deathmatch

    /// Ends a deathmatch whose time is over, or in which someone has won (`CheckDMRules`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func checkDeathmatchEnd(in engine: inout some GameEngine) throws(EngineError) {
        guard level.intermissionStart == 0, engine.isDeathmatch else { return }
        let timeLimit = engine.value(of: "timelimit")
        if timeLimit != 0, level.time >= timeLimit * 60 {
            engine.broadcast("Timelimit hit.\n", level: .high)
            try endDeathmatchLevel(in: &engine)
            return
        }
        let scoreLimit = engine.value(of: "fraglimit")
        guard scoreLimit != 0 else { return }
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse,
                let score = self[player: player]?.visit.score, Float(score) >= scoreLimit
            else { continue }
            engine.broadcast("Fraglimit hit.\n", level: .high)
            try endDeathmatchLevel(in: &engine)
            return
        }
    }

    /// Goes on to the next map of a deathmatch (`EndDMLevel`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func endDeathmatchLevel(in engine: inout some GameEngine) throws(EngineError) {
        let maps = (engine.variables["sv_maplist"]?.text ?? "")
            .split { " ,\n\r".contains($0) || $0 == "\r\n" }.map(String.init)
        let position = maps.firstIndex { $0.isEqualIgnoringASCIICase(to: level.mapName) }
        if engine.deathmatchRules.contains(.sameLevel) {
            try leaveThroughNewExit(to: level.mapName, in: &engine)
        } else if let position {
            try leaveThroughNewExit(to: maps[(position + 1) % maps.count], in: &engine)
        } else if !level.nextMap.isEmpty {
            try leaveThroughNewExit(to: level.nextMap, in: &engine)
        } else if let exit = entity(ofClass: "target_changelevel", after: nil, in: engine) {
            try beginIntermission(to: self[exit].keys.map ?? "", in: &engine)
        } else {
            try leaveThroughNewExit(to: level.mapName, in: &engine)
        }
    }

    /// Makes an exit to a map, and goes through it (`CreateTargetChangeLevel`).
    ///
    /// - Parameters:
    ///   - map: The map.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the game is full.
    private mutating func leaveThroughNewExit(
        to map: String, in engine: inout some GameEngine
    ) throws(EngineError) {
        let exit = try spawn(in: &engine)
        self[exit].className = "target_changelevel"
        level.nextMap = map
        self[exit].keys.map = map
        try beginIntermission(to: map, in: &engine)
    }
}
