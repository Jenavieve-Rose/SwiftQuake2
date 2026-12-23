// SPDX-License-Identifier: GPL-2.0-or-later
// Cmd_Say_f, Cmd_Players_f and Cmd_PlayerList_f of id's game/g_cmds.c.
import Quake2Commands
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// How many characters of what a player says are sent, with the name in front.
    private static let chatLimit = 150

    // MARK: Talking

    /// Lets a player say something to everyone or to the team (`Cmd_Say_f`).
    ///
    /// - Parameters:
    ///   - line: The command.
    ///   - player: The player.
    ///   - toTeam: Whether only the team hears it. Without teams everyone does.
    ///   - withCommand: Whether the name of the command is a part of what is said.
    ///   - engine: What the game can ask of the server.
    mutating func say(
        _ line: CommandLine, by player: EntityNumber, toTeam: Bool = false, withCommand: Bool = false,
        in engine: inout some GameEngine
    ) {
        guard withCommand || line.arguments.count >= 2, let name = self[player: player]?.belongings.name else { return }
        let rules = engine.deathmatchRules
        let isPrivate = toTeam && !rules.isDisjoint(with: [.modelTeams, .skinTeams])
        var words = line.argumentText
        if withCommand {
            words = "\(line[0]) \(words)"
        } else if words.hasPrefix("\"") {
            words = String(words.unicodeScalars.dropFirst().dropLast().map(Character.init))
        }
        let text = (isPrivate ? "(\(name)): " : "\(name): ") + words
        guard mayTalk(player, in: &engine) else { return }
        let message = text.cut(to: Self.chatLimit) + "\n"
        if engine.value(of: "dedicated") != 0 { engine.print(message, to: nil, level: .chat) }
        for index in 1...session.maximumPlayers {
            guard let other = EntityNumber(index), engine[other].isInUse else { continue }
            if isPrivate, !areInSameTeam(player, other, by: rules) { continue }
            engine.print(message, to: other, level: .chat)
        }
    }

    /// Returns whether a player may talk now, and silences one who talks too much for a while.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if nothing is to be sent.
    private mutating func mayTalk(_ player: EntityNumber, in engine: inout some GameEngine) -> Bool {
        let allowed = engine.value(of: "flood_msgs")
        guard allowed != 0, var chat = self[player: player]?.chat else { return true }
        if level.time < chat.silencedUntil {
            let seconds = Int32(truncatingLikeX86: Double(chat.silencedUntil - level.time))
            engine.print("You can't talk for \(seconds) more seconds\n", to: player, level: .high)
            return false
        }
        // The game remembers only so many messages of each player.
        let count = min(max(allowed, 1), Float(ChatHistory.capacity))
        var index = Int(Float(chat.head) - count + 1)
        if index < 0 { index += ChatHistory.capacity }
        let time = chat.times[index]
        if time != 0, level.time - time < engine.value(of: "flood_persecond") {
            let delay = engine.value(of: "flood_waitdelay")
            chat.silencedUntil = level.time + delay
            self[player: player]?.chat = chat
            let seconds = Int32(truncatingLikeX86: Double(delay))
            engine.print(
                "Flood protection:  You can't talk for \(seconds) seconds.\n", to: player, level: .chat)
            return false
        }
        chat.head = (chat.head + 1) % ChatHistory.capacity
        chat.times[chat.head] = level.time
        self[player: player]?.chat = chat
        return true
    }

    // MARK: Lists of players

    /// Tells a player who is there, those with the fewest frags first (`Cmd_Players_f`).
    ///
    /// - Parameters:
    ///   - player: The player who asks.
    ///   - engine: What the game can ask of the server.
    func listByScore(for player: EntityNumber, in engine: inout some GameEngine) {
        var present: [(frags: Int32, name: String)] = []
        for (index, record) in players.enumerated() where record.belongings.isConnected {
            guard let number = EntityNumber(index + 1) else { continue }
            let frags = engine[player: number]?.state.statistics[PlayerStatistic.frags] ?? 0
            present.append((Int32(frags), record.belongings.name))
        }
        present.sort { $0.frags < $1.frags }
        var text = ""
        for (frags, name) in present {
            let line = "\(frags.padded(to: 3)) \(name)\n"
            if line.unicodeScalars.count + text.unicodeScalars.count > 1180 {
                text += "...\n"
                break
            }
            text += line
        }
        engine.print("\(text)\n\(present.count) players\n", to: player, level: .high)
    }

    /// Tells a player how long each player has been there, with ping, points and name (`Cmd_PlayerList_f`).
    ///
    /// - Parameters:
    ///   - player: The player who asks.
    ///   - engine: What the game can ask of the server.
    func listPlayers(for player: EntityNumber, in engine: inout some GameEngine) {
        var text = ""
        for index in 1...session.maximumPlayers {
            guard let other = EntityNumber(index), engine[other].isInUse, let record = self[player: other] else {
                continue
            }
            let frames = level.frameNumber - record.visit.enterFrame
            let time = "\((frames / 600).padded(to: 2, with: "0")):\((frames % 600 / 10).padded(to: 2, with: "0"))"
            let ping = (engine[player: other]?.ping ?? 0).padded(to: 4)
            let note = record.visit.isSpectator ? " (spectator)" : ""
            let line = "\(time) \(ping) \(record.visit.score.padded(to: 3)) \(record.belongings.name)\(note)\n"
            if text.unicodeScalars.count + line.unicodeScalars.count > 1350 {
                text += "And more...\n"
                break
            }
            text += line
        }
        engine.print(text, to: player, level: .high)
    }
}
