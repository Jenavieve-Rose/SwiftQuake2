// SPDX-License-Identifier: GPL-2.0-or-later
// SV_Frame and the functions that it calls, of id's server/sv_main.c.
import Quake2Collision
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// How long a frame of the game lasts, in milliseconds.
private let frameLength: Int32 = 100

extension GameServer {
    /// Lets time pass: takes the players' packets, and runs a frame of the game when one is due (`SV_Frame`).
    ///
    /// - Parameters:
    ///   - milliseconds: How much time has passed since the last call.
    ///   - clock: The host's clock, in milliseconds.
    /// - Returns: `true` if a frame of the game has run.
    /// - Throws: `EngineError` if the level can't go on.
    @discardableResult
    public func advance(by milliseconds: Int32, at clock: Int32) async throws(EngineError) -> Bool {
        self.clock = clock
        guard isRunning else { return false }
        time &+= milliseconds
        // id's server draws one number in each frame, so that the challenges depend on the time.
        _ = random.next()
        engine.areas.showsEverything = engine.variables[ServerVariables.ignoresAreas]
        try checkTimeouts()
        try readPackets()
        if !engine.variables[ServerVariables.isTimeDemo], time < levelTime {
            if levelTime &- time > frameLength {
                if engine.variables[ServerVariables.showsClamp] { engine.log("sv lowclamp\n") }
                time = levelTime &- frameLength
            }
            return false
        }
        updatePings()
        grantCommandTime()
        try runGameFrame()
        try await sendClientMessages()
        recordFrame()
        clearEvents()
        return true
    }

    /// Drops the players from whom nothing has come for long, and frees the places of those who left
    /// (`SV_CheckTimeouts`).
    ///
    /// - Throws: `EngineError` if the level can't go on.
    private func checkTimeouts() throws(EngineError) {
        let dropPoint = time(before: engine.variables[ServerVariables.timeout])
        let zombiePoint = time(before: engine.variables[ServerVariables.zombieTime])
        for place in engine.clients.indices {
            engine.clients[place].lastMessageTime = min(engine.clients[place].lastMessageTime, time)
            let client = engine.clients[place]
            if client.phase == .zombie, client.lastMessageTime < zombiePoint {
                engine.clients[place].phase = .free
            } else if client.phase.isJoined, client.lastMessageTime < dropPoint {
                engine.broadcast("\(client.name) timed out\n", level: .high)
                try dropClient(at: place)
                engine.clients[place].phase = .free
            }
        }
    }

    /// Returns a moment some seconds ago.
    ///
    /// - Parameter seconds: How long ago.
    /// - Returns: The server's time then.
    private func time(before seconds: Float) -> Int32 {
        Int32(truncatingLikeX86: Double(Float(time) - 1000 * seconds))
    }

    /// Works out how long each player's answers take on average (`SV_CalcPings`).
    private func updatePings() {
        for place in engine.clients.indices where engine.clients[place].phase == .spawned {
            let answers = engine.clients[place].latencies.filter { $0 > 0 }
            let ping = answers.isEmpty ? 0 : answers.reduce(0, &+) / Int32(answers.count)
            engine.clients[place].ping = ping
            engine[player: engine.clients[place].entity]?.ping = ping
        }
    }

    /// Gives every player time to move again, every sixteen frames (`SV_GiveMsec`).
    private func grantCommandTime() {
        guard frameNumber & 15 == 0 else { return }
        for place in engine.clients.indices where engine.clients[place].phase != .free {
            engine.clients[place].commandTime = ServerClient.commandTimeAllowance
        }
    }

    /// Runs the game for a tenth of a second (`SV_RunGameFrame`).
    ///
    /// The number of the frame goes up even while the game is paused, because the clients' frames are told apart by it.
    ///
    /// - Throws: `EngineError` if the level can't go on.
    private func runGameFrame() throws(EngineError) {
        frameNumber &+= 1
        levelTime = frameNumber &* frameLength
        guard !engine.variables[ServerVariables.isPaused] || engine.clients.count > 1 else { return }
        try callGame { (game, engine) throws(EngineError) in try game.runFrame(in: &engine) }
        if levelTime < time {
            if engine.variables[ServerVariables.showsClamp] { engine.log("sv highclamp\n") }
            time = levelTime
        }
    }

    /// Forgets the events of the entities, which are sent once (`SV_PrepWorldFrame`).
    private func clearEvents() {
        for index in 0..<engine.entityCount {
            guard let number = EntityNumber(index) else { continue }
            engine[number].state.event = .none
        }
    }

    /// Takes a player out of the game (`SV_DropClient`).
    ///
    /// The place stays taken for a while, so that the last message can be sent again.
    ///
    /// - Parameter place: The player's place.
    /// - Throws: `EngineError` if the level can't go on.
    func dropClient(at place: Int) throws(EngineError) {
        engine.clients[place].channel.reliable.write(.disconnect)
        // id's server asked whether the player had entered, and so left the body of one who had just reconnected
        // (bug B-6.24).
        if engine.clients[place].hasBody {
            engine.clients[place].hasBody = false
            let player = engine.clients[place].entity
            try callGame { (game, engine) throws(EngineError) in try game.disconnect(player, in: &engine) }
        }
        engine.clients[place].phase = .zombie
        engine.clients[place].name = ""
    }
}
