// SPDX-License-Identifier: GPL-2.0-or-later
// respawn and spectator_respawn of id's game/p_client.c.
import Quake2Collision
import Quake2Commands
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Coming back

    /// Brings a dead player back, or in a game for one offers the saved games (`respawn`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func respawn(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard engine.isDeathmatch || engine.isCooperative else {
            engine.addCommand("menu_loadgame\n")
            return
        }
        // Those who only watch leave no body.
        if self[player].movement != .noClip { leaveBody(of: player, in: &engine) }
        engine[player].flags.remove(.hidden)
        try putIn(player, in: &engine)
        engine[player].state.event = .playerTeleport
        holdArrived(player, in: &engine)
        let newRespawnTime = level.time
        self[player: player]?.respawnTime = newRespawnTime
    }

    /// Holds a player who has just come in place for a moment.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private func holdArrived(_ player: EntityNumber, in engine: inout some GameEngine) {
        engine[player: player]?.state.movement.flags = .teleported
        engine[player: player]?.state.movement.timer = Self.arrivalPause
    }

    /// Lets a player begin to watch or to play, if the rules allow it (`spectator_respawn`).
    ///
    /// - Parameters:
    ///   - player: The player, whose wish differs from what the player does.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func switchWatching(
        of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let belongings = self[player: player]?.belongings else { return }
        let watches = belongings.wantsToWatch
        if let refusal = switchRefusal(of: belongings, in: engine) {
            engine.print(refusal, to: player, level: .high)
            self[player: player]?.belongings.wantsToWatch = !watches
            engine.send(.commands("spectator \(watches ? 0 : 1)\n"), toPlayer: player, isReliable: true)
            return
        }
        self[player: player]?.belongings.savedScore = 0
        self[player: player]?.visit.score = 0
        engine[player].flags.remove(.hidden)
        try putIn(player, in: &engine)
        let nowWatches = self[player: player]?.belongings.wantsToWatch ?? false
        if !nowWatches {
            showArrival(.login, of: player, in: &engine)
            holdArrived(player, in: &engine)
        }
        let newRespawnTime = level.time
        self[player: player]?.respawnTime = newRespawnTime
        let name = self[player: player]?.belongings.name ?? ""
        let news = nowWatches ? "has moved to the sidelines" : "joined the game"
        engine.broadcast("\(name) \(news)\n", level: .high)
    }

    /// Returns why a player may not begin to watch or to play.
    ///
    /// - Parameters:
    ///   - belongings: What the player wants and says.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The message for the player, or `nil` if the player may.
    private func switchRefusal(of belongings: Belongings, in engine: borrowing some GameEngine) -> String? {
        guard belongings.wantsToWatch else {
            let word = belongings.userInfo["password"] ?? ""
            return isPassword(word, for: "password", in: engine) ? nil : "Password incorrect.\n"
        }
        let word = belongings.userInfo["spectator"] ?? ""
        guard isPassword(word, for: "spectator_password", in: engine) else {
            return "Spectator password incorrect.\n"
        }
        let isFull = Float(watcherCount(in: engine)) >= engine.value(of: "maxspectators")
        return isFull ? "Server spectator limit is full." : nil
    }
}
