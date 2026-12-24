// SPDX-License-Identifier: GPL-2.0-or-later
// The operator's commands of id's server/sv_ccmds.c.
public import Quake2Commands
public import Quake2Foundation
import Quake2Game
import Quake2Networking

/// The commands that whoever runs the server can type.
///
/// The host registers them with its console. Phase 17 adds `heartbeat` and `setmaster`.
///
/// ```swift
/// for command in OperatorCommand.allCases { interpreter.register(command.rawValue, handler: .server(command)) }
/// ```
public enum OperatorCommand: String, CaseIterable, Sendable {
    /// Goes to a map as if the game had only just begun.
    case map

    /// Goes to the next map of a game.
    case gameMap = "gamemap"

    /// Shows a demo or a film.
    case demoMap = "demomap"

    /// Saves the game.
    case save

    /// Goes on with a saved game.
    case load

    /// Throws a player out.
    case kick

    /// Lists the players.
    case status

    /// Lists the server's settings.
    case serverInfo = "serverinfo"

    /// Lists a player's settings.
    case dumpUser = "dumpuser"

    /// Says something to all players. Only a program that is nothing but a server has it.
    case say

    /// Starts to record everything in the level.
    case serverRecord = "serverrecord"

    /// Ends the recording.
    case serverStop = "serverstop"

    /// Ends the game.
    case killServer = "killserver"

    /// Lets the game carry out a command.
    case game = "sv"
}

extension GameServer {
    /// Carries out a command of the operator.
    ///
    /// - Parameters:
    ///   - command: The command.
    ///   - line: Its words.
    /// - Throws: `EngineError` if the level can't go on, or a new one can't be played.
    public func run(_ command: OperatorCommand, _ line: CommandLine) async throws(EngineError) {
        switch command {
        case .map: try await runMapCommand(line)
        case .gameMap: try await runGameMapCommand(line)
        case .demoMap: try await changeLevel(to: line[1], isAttractLoop: true)
        case .save: saveGame(line)
        case .load: try await loadGame(line)
        case .kick: try kick(line)
        case .status: printStatus()
        case .serverInfo:
            engine.log("Server info settings:\n\(engine.variables.infoString(of: .serverInfo).listing)")
        case .dumpUser: printUserInfo(line)
        case .say: say(line)
        case .serverRecord: startRecording(line)
        case .serverStop: stopRecording()
        case .killServer:
            guard isRunning else { return }
            shutDown(message: "Server was killed.\n", reconnects: false)
            ask(.openNetwork(false))
        case .game:
            guard game != nil else { return engine.log("No game loaded.\n") }
            try callGame { (game, engine) throws(EngineError) in
                engine.commandLine = line
                try game.runServerCommand(in: &engine)
            }
        }
    }

    /// Finds the player that a command names (`SV_SetPlayer`).
    ///
    /// - Parameter text: The number of a place, or a name.
    /// - Returns: The place, or `nil` with a message if there is no such player.
    private func place(named text: String) -> Int? {
        if let first = text.utf8.first, UInt8(ascii: "0")...UInt8(ascii: "9") ~= first {
            let place = Int(Int32(cText: text))
            guard engine.clients.indices.contains(place) else {
                engine.log("Bad client slot: \(place)\n")
                return nil
            }
            if engine.clients[place].phase != .free { return place }
            engine.log("Client \(place) is not active\n")
            return nil
        }
        if let place = engine.clients.firstIndex(where: { $0.phase != .free && $0.name == text }) { return place }
        engine.log("Userid \(text) is not on the server\n")
        return nil
    }

    /// Throws a player out (`SV_Kick_f`).
    ///
    /// - Parameter line: The command, with the player's place or name.
    /// - Throws: `EngineError` if the level can't go on.
    private func kick(_ line: CommandLine) throws(EngineError) {
        guard isRunning else { return engine.log("No server running.\n") }
        guard line.arguments.count == 2 else { return engine.log("Usage: kick <userid>\n") }
        guard let place = place(named: line[1]) else { return }
        engine.broadcast("\(engine.clients[place].name) was kicked\n", level: .high)
        engine.clients[place].print("You were kicked from the game\n", level: .high)
        try dropClient(at: place)
        engine.clients[place].lastMessageTime = time
    }

    /// Lists the players (`SV_Status_f`).
    private func printStatus() {
        guard isRunning else { return engine.log("No server running.\n") }
        var text = "map              : \(levelName)\n"
        text += "num score ping name            lastmsg address               qport \n"
        text += "--- ----- ---- --------------- ------- --------------------- ------\n"
        for (place, client) in engine.clients.enumerated() where client.phase != .free {
            let ping =
                switch client.phase {
                case .connected: "CNCT"
                case .zombie: "ZMBI"
                default: "\(min(client.ping, 9999))".padded(to: 4)
                }
            text += "\("\(place)".padded(to: 3)) \("\(score(of: client))".padded(to: 5)) \(ping) "
            text += client.name.filled(to: 16) + "\(time &- client.lastMessageTime)".padded(to: 7) + " "
            text += client.channel.remoteAddress.text.filled(to: 22)
            text += "\(client.channel.clientPort)".padded(to: 5) + "\n"
        }
        engine.log(text + "\n")
    }

    /// Lists a player's settings (`SV_DumpUser_f`).
    ///
    /// - Parameter line: The command, with the player's place or name.
    private func printUserInfo(_ line: CommandLine) {
        guard line.arguments.count == 2 else { return engine.log("Usage: info <userid>\n") }
        guard let place = place(named: line[1]) else { return }
        engine.log("userinfo\n--------\n\(engine.clients[place].userInfo.listing)")
    }

    /// Says something to all players (`SV_ConSay_f`).
    ///
    /// - Parameter line: The command, with the text.
    private func say(_ line: CommandLine) {
        guard line.arguments.count >= 2 else { return }
        var text = line.argumentText
        if text.hasPrefix("\"") { text = String(text.dropFirst().dropLast()) }
        for place in engine.clients.indices where engine.clients[place].phase == .spawned {
            engine.clients[place].print("console: \(text)\n", level: .chat)
        }
    }
}
