// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Collision
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// A game in which nothing happens by itself, and which counts what the server asks of it.
///
/// It refuses whoever has another password than the console variable `password`, and whoever comes from the address in
/// `banned`, as id's games do.
///
/// ```swift
/// #expect(room.server.game?.beginCount == 1)
/// ```
struct QuietGame: UnsavedGame {
    /// How often a player has entered a map.
    var beginCount = 0

    /// How often a player has left.
    var leaveCount = 0

    /// The lines that players have typed.
    var lines: [String] = []

    /// The movements of the players, in milliseconds.
    var movements: [UInt8] = []

    /// The settings that a player had last.
    var userInfo = InfoString(text: "")

    mutating func start(in engine: inout some GameEngine) throws(EngineError) {
        engine.variables.register("password", default: "", flags: [])
        engine.variables.register("banned", default: "", flags: [])
    }

    mutating func shutDown(in engine: inout some GameEngine) {}

    mutating func spawnEntities(
        ofMap map: String, text: String, spawnPoint: String, in engine: inout some GameEngine
    ) throws(EngineError) {
        engine.entityCount = 32
    }

    mutating func runFrame(in engine: inout some GameEngine) throws(EngineError) {}

    mutating func connect(
        _ player: EntityNumber, userInfo: inout InfoString, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        let password = engine.variables["password"]?.text ?? ""
        let banned = engine.variables["banned"]?.text ?? ""
        guard password == userInfo["password"] ?? "", banned.isEmpty || banned != userInfo["ip"] else {
            try? userInfo.set("Go away.", forKey: "rejmsg")
            return false
        }
        engine[player: player] = SharedPlayer()
        return true
    }

    mutating func update(
        _ userInfo: inout InfoString, of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        self.userInfo = userInfo
    }

    mutating func begin(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        beginCount += 1
        engine[player].isInUse = true
        engine[player].state.origin = TestRoom.start
        engine[player: player]?.state.movement.origin = SIMD3<Int16>(TestRoom.start * 8)
    }

    mutating func disconnect(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        leaveCount += 1
        engine[player].isInUse = false
    }

    mutating func runCommand(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        lines.append(engine.commandLine.name)
    }

    mutating func move(
        _ player: EntityNumber, by command: UserCommand, in engine: inout some GameEngine
    ) throws(EngineError) {
        movements.append(command.milliseconds)
        guard let state = engine[player: player]?.state.movement else { return }
        let result = engine.run(PlayerMove(of: player, from: state, by: command, wasMoved: false))
        engine[player: player]?.state.movement = result.state
        engine[player].state.origin = SIMD3<Float>(result.state.origin) * 0.125
    }

    mutating func runServerCommand(in engine: inout some GameEngine) throws(EngineError) {}
}
