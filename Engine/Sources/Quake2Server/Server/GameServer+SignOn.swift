// SPDX-License-Identifier: GPL-2.0-or-later
// SV_New_f, SV_Configstrings_f, SV_Baselines_f and SV_Begin_f of id's server/sv_user.c.
import Quake2Collision
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// How many bytes wait at most before the rest of a list is left for the next request.
private let signOnSize = MessageLimits.packetSize / 2

extension GameServer {
    /// Tells a client which game and map are played (`SV_New_f`).
    ///
    /// A client asks for it after joining and after each change of map.
    ///
    /// - Parameter place: The player's place.
    /// - Throws: `EngineError.drop` if a demo is to be shown that doesn't exist.
    func sendServerData(toPlace place: Int) throws(EngineError) {
        engine.logForDevelopers("New() from \(engine.clients[place].name)\n")
        guard isSigningOn(place, "New") else { return }
        if engine.phase == .demo {
            // The demo has its own data for the client.
            try openDemo()
            return
        }
        let isPicture = engine.phase == .cinematic || engine.phase == .picture
        let data = ServerData(
            version: .current, serverCount: spawnCount, isRecorded: isAttractLoop,
            gameFolder: engine.variables[ServerVariables.gameFolder], playerIndex: isPicture ? nil : place,
            mapName: engine.configStrings[.mapName])
        engine.clients[place].channel.reliable.write(.serverData(data))
        guard engine.phase == .playing else { return }
        engine.clients[place].lastCommand = .init()
        engine.clients[place].channel.reliable.write(.commands("cmd configstrings \(spawnCount) 0\n"))
    }

    /// Returns whether a client is still joining.
    ///
    /// - Parameters:
    ///   - place: The player's place.
    ///   - request: What the client asked for.
    /// - Returns: `false` if the player is in the map already. The console says so.
    private func isSigningOn(_ place: Int, _ request: String) -> Bool {
        guard engine.clients[place].phase != .connected else { return true }
        engine.log("\(request) not valid -- already spawned\n")
        return false
    }

    /// Returns whether a request is for the current map.
    ///
    /// If not, the client starts again.
    ///
    /// - Parameters:
    ///   - line: The request, with the number of the map.
    ///   - place: The player's place.
    ///   - name: What the console calls the request.
    /// - Returns: `true` if it is.
    /// - Throws: `EngineError` as ``sendServerData(toPlace:)`` does.
    private func isForThisLevel(_ line: CommandLine, _ place: Int, _ name: String) throws(EngineError) -> Bool {
        if Int32(cText: line[1]) == spawnCount { return true }
        engine.log("\(name) from different level\n")
        try sendServerData(toPlace: place)
        return false
    }

    /// Returns where in a list a request begins.
    ///
    /// id's server looked in front of the list if it was told to, and sent what was in its memory there (bug B-6.1).
    ///
    /// - Parameters:
    ///   - line: The request.
    ///   - count: The length of the list.
    /// - Returns: The position, or `nil` with a message if it is outside the list.
    private func start(of line: CommandLine, count: Int) -> Int? {
        let start = Int(Int32(cText: line[2]))
        if 0...count ~= start { return start }
        engine.log("\(line.name) \(start) not valid, ignored\n")
        return nil
    }

    /// Sends a client the next of the level's texts (`SV_Configstrings_f`).
    ///
    /// - Parameters:
    ///   - line: The request, with the number of the map and of the first text.
    ///   - place: The player's place.
    /// - Throws: `EngineError` as ``sendServerData(toPlace:)`` does.
    func sendConfigStrings(_ line: CommandLine, toPlace place: Int) throws(EngineError) {
        engine.logForDevelopers("Configstrings() from \(engine.clients[place].name)\n")
        guard isSigningOn(place, "configstrings"), try isForThisLevel(line, place, "SV_Configstrings_f"),
            var next = start(of: line, count: ConfigStringIndex.count)
        else { return }
        while engine.clients[place].channel.reliable.bytes.count < signOnSize,
            let index = ConfigStringIndex(rawValue: next)
        {
            if !engine.configStrings.isEmpty(index) {
                engine.clients[place].channel.reliable.write(.configString(index, engine.configStrings[index]))
            }
            next += 1
        }
        let isDone = next == ConfigStringIndex.count
        let command = isDone ? "baselines \(spawnCount) 0" : "configstrings \(spawnCount) \(next)"
        engine.clients[place].channel.reliable.write(.commands("cmd \(command)\n"))
    }

    /// Sends a client the next of the entities as they were at the start (`SV_Baselines_f`).
    ///
    /// - Parameters:
    ///   - line: The request, with the number of the map and of the first entity.
    ///   - place: The player's place.
    /// - Throws: `EngineError` as ``sendServerData(toPlace:)`` does.
    func sendBaselines(_ line: CommandLine, toPlace place: Int) throws(EngineError) {
        engine.logForDevelopers("Baselines() from \(engine.clients[place].name)\n")
        guard isSigningOn(place, "baselines"), try isForThisLevel(line, place, "SV_Baselines_f"),
            var next = start(of: line, count: MessageLimits.entityCount)
        else { return }
        let nothing = EntityState(number: .world)
        while engine.clients[place].channel.reliable.bytes.count < signOnSize, let number = EntityNumber(next) {
            let state = baselines[number]
            if state.isWorthBaseline, let delta = EntityDelta(from: nothing, to: state, isNew: true, isForced: true) {
                engine.clients[place].channel.reliable.write(.baseline(delta))
            }
            next += 1
        }
        let isDone = next == MessageLimits.entityCount
        let command = isDone ? "precache \(spawnCount)\n" : "cmd baselines \(spawnCount) \(next)\n"
        engine.clients[place].channel.reliable.write(.commands(command))
    }

    /// Lets a player into the map, once for each map (`SV_Begin_f`, bug B-6.5).
    ///
    /// - Parameters:
    ///   - line: The request, with the number of the map.
    ///   - place: The player's place.
    /// - Throws: `EngineError` if the level can't go on.
    func begin(_ line: CommandLine, atPlace place: Int) throws(EngineError) {
        engine.logForDevelopers("Begin() from \(engine.clients[place].name)\n")
        guard try isForThisLevel(line, place, "SV_Begin_f"), isSigningOn(place, "begin") else { return }
        engine.clients[place].phase = .spawned
        engine.clients[place].hasBody = true
        let player = engine.clients[place].entity
        try callGame { (game, engine) throws(EngineError) in try game.begin(player, in: &engine) }
        ask(.restoreCommands)
    }
}
