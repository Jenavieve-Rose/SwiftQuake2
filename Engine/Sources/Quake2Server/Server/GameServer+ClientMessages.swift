// SPDX-License-Identifier: GPL-2.0-or-later
// SV_ExecuteClientMessage, SV_ExecuteUserCommand and SV_ClientThink of id's server/sv_user.c.
import Quake2Collision
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// How many typed commands of one packet are carried out, counted from 1 (`MAX_STRINGCMDS`).
private let commandLimit = 8

/// From how many lost packets on nothing is made up for.
private let hopelessLoss = 20

extension GameServer {
    /// Carries out what a player's packet says (`SV_ExecuteClientMessage`).
    ///
    /// A damaged packet drops the player before anything in it is carried out. id's server did what came before the
    /// damage.
    ///
    /// - Parameters:
    ///   - payload: The packet without its header.
    ///   - place: The player's place.
    /// - Throws: `EngineError` if the level can't go on.
    func execute(_ payload: [UInt8], fromPlace place: Int) throws(EngineError) {
        let messages: [ClientMessage]
        do throws(MalformedDataError) {
            messages = try ClientMessage.decode(payload, sequence: engine.clients[place].channel.incomingSequence)
        } catch {
            engine.log("SV_ReadClientMessage: badread\n")
            try dropClient(at: place)
            return
        }
        var hasMoved = false
        var commandCount = 0
        for message in messages {
            switch message {
            case .nothing: break
            case .userInfo(let text):
                let address = engine.clients[place].channel.remoteAddress
                if let userInfo = settings(from: text, of: address) { try takeUserInfo(userInfo, ofPlace: place) }
            case .move(let move):
                // Two moves in one packet are an attempt to cheat.
                guard !hasMoved else { return }
                hasMoved = true
                guard try execute(move, fromPlace: place) else { return }
            case .command(let text):
                commandCount += 1
                if commandCount < commandLimit { try execute(text, fromPlace: place) }
                if engine.clients[place].phase == .zombie { return }
            }
        }
    }

    // MARK: Moving

    /// Moves a player, and makes up for lost packets.
    ///
    /// - Parameters:
    ///   - move: The last three commands, and the last frame that the client has.
    ///   - place: The player's place.
    /// - Returns: `false` if the rest of the packet is to be ignored, because the checksum is wrong.
    /// - Throws: `EngineError` if the level can't go on.
    private func execute(_ move: MoveMessage, fromPlace place: Int) throws(EngineError) -> Bool {
        noteLastFrame(move.lastFrame, ofPlace: place)
        guard engine.clients[place].phase == .spawned else {
            engine.clients[place].lastFrame = -1
            return true
        }
        guard move.isGenuine else {
            engine.logForDevelopers("Failed command checksum for \(engine.clients[place].name)\n")
            return false
        }
        guard let newest = move.commands.last else { return true }
        if !engine.variables[ServerVariables.isPaused] {
            let lost = engine.clients[place].channel.dropped
            if lost < hopelessLoss {
                for _ in 0..<max(0, lost - 2) {
                    try movePlayer(at: place, by: engine.clients[place].lastCommand)
                }
                for command in move.commands.dropLast().suffix(min(lost, 2)) { try movePlayer(at: place, by: command) }
            }
            try movePlayer(at: place, by: newest)
        }
        engine.clients[place].lastCommand = newest
        return true
    }

    /// Notes which frame a client has, and how long the answer took.
    ///
    /// - Parameters:
    ///   - number: The frame's number.
    ///   - place: The player's place.
    private func noteLastFrame(_ number: Int32, ofPlace place: Int) {
        guard number != engine.clients[place].lastFrame else { return }
        engine.clients[place].lastFrame = number
        guard number > 0 else { return }
        let sentTime = engine.clients[place].frames[Int(number) & ClientFrame.mask].sentTime
        engine.clients[place].latencies[Int(number) & (ServerClient.latencyCount - 1)] = time &- sentTime
    }

    /// Lets the game move a player, unless the player has used up the time (`SV_ClientThink`).
    ///
    /// - Parameters:
    ///   - place: The player's place.
    ///   - command: The movement.
    /// - Throws: `EngineError` if the level can't go on.
    private func movePlayer(at place: Int, by command: UserCommand) throws(EngineError) {
        engine.clients[place].commandTime &-= Int32(command.milliseconds)
        if engine.clients[place].commandTime < 0, engine.variables[ServerVariables.enforcesTime] {
            engine.logForDevelopers("commandMsec underflow from \(engine.clients[place].name)\n")
            return
        }
        let player = engine.clients[place].entity
        try callGame { (game, engine) throws(EngineError) in try game.move(player, by: command, in: &engine) }
    }

    // MARK: Typed commands

    /// Carries out a player's command, or gives it to the game (`SV_ExecuteUserCommand`).
    ///
    /// The names of variables in it stay as they are. id's server replaced them with its own settings, its password
    /// among them (bug B-1.3).
    ///
    /// - Parameters:
    ///   - text: The command.
    ///   - place: The player's place.
    /// - Throws: `EngineError` if the level can't go on.
    private func execute(_ text: String, fromPlace place: Int) throws(EngineError) {
        let line = CommandLine(text)
        switch line.name {
        case "new": try sendServerData(toPlace: place)
        case "configstrings": try sendConfigStrings(line, toPlace: place)
        case "baselines": try sendBaselines(line, toPlace: place)
        case "begin": try begin(line, atPlace: place)
        case "nextserver": skipToNextLevel(line, fromPlace: place)
        case "disconnect": try dropClient(at: place)
        case "info": engine.log(engine.variables.infoString(of: .serverInfo).listing)
        // Phase 17 gives files. Until then the answer is that there are none.
        case "download": engine.clients[place].channel.reliable.write(.download(.missing))
        case "nextdl": break
        default:
            // Someone who hasn't entered the map yet has no body to command (bug B-6.6).
            guard engine.phase == .playing, engine.clients[place].phase == .spawned else { return }
            let player = engine.clients[place].entity
            try callGame { (game, engine) throws(EngineError) in
                engine.commandLine = line
                try game.runCommand(of: player, in: &engine)
            }
        }
    }

    /// Goes on after a film, a picture or a demo, because a player has seen enough (`SV_Nextserver_f`).
    ///
    /// - Parameters:
    ///   - line: The command, with the number of the level that the player saw.
    ///   - place: The player's place.
    private func skipToNextLevel(_ line: CommandLine, fromPlace place: Int) {
        guard Int32(cText: line[1]) == spawnCount else {
            engine.logForDevelopers("Nextserver() from wrong level, from \(engine.clients[place].name)\n")
            return
        }
        engine.logForDevelopers("Nextserver() from \(engine.clients[place].name)\n")
        goToNextLevel()
    }

    /// Asks the console for the level after a film, a picture or a demo, or for the end (`SV_Nextserver`).
    func goToNextLevel() {
        let isCooperative = engine.variables[ServerVariables.cooperative]
        if engine.phase == .playing || (engine.phase == .picture && !isCooperative) { return }
        // Another request for the same level doesn't count any more.
        spawnCount &+= 1
        let next = engine.variables[ServerVariables.nextServer]
        ask(.run(next.isEmpty ? "killserver\n" : "\(next)\n"))
        engine.variables.set("nextserver", to: "")
    }
}
