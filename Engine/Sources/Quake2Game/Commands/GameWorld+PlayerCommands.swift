// SPDX-License-Identifier: GPL-2.0-or-later
// ClientCommand, Cmd_PutAway_f, Cmd_Kill_f and Cmd_Wave_f of id's game/g_cmds.c.
import Quake2Commands
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// How many seconds after coming back a player can't choose to die.
    private static let lifeBeforeSuicide: Float = 5

    /// Carries out a command of a player's console (`ClientCommand`).
    ///
    /// The command comes from the player's machine, so that it can hold anything. What isn't a command is said to
    /// everyone.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func runCommand(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard self[player: player] != nil else { return }
        let line = engine.commandLine
        let name = line[0].lowercasedASCII
        switch name {
        case "players": listByScore(for: player, in: &engine)
        case "say": say(line, by: player, in: &engine)
        case "say_team": say(line, by: player, toTeam: true, in: &engine)
        case "score": switchScoreboard(of: player, in: &engine)
        case "help": switchHelp(of: player, in: &engine)
        default:
            guard level.intermissionStart == 0 else { return }
            if try runItemCommand(name, line, of: player, in: &engine) { return }
            if try runCheat(name, line, of: player, in: &engine) { return }
            try runOtherCommand(name, line, of: player, in: &engine)
        }
    }

    /// Carries out a command that has nothing to do with items, or says it to everyone.
    ///
    /// - Parameters:
    ///   - name: The command in small letters.
    ///   - line: The command with its arguments.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func runOtherCommand(
        _ name: String, _ line: CommandLine, of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch name {
        case "kill": try commitSuicide(player, in: &engine)
        case "putaway": self[player: player]?.panels = []
        case "wave": gesture(Int32(cText: line[1]), by: player, in: &engine)
        case "playerlist": listPlayers(for: player, in: &engine)
        default: say(line, by: player, withCommand: true, in: &engine)
        }
    }

    /// Lets a player die by choice (`Cmd_Kill_f`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func commitSuicide(
        _ player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let time = self[player: player]?.respawnTime, level.time - time >= Self.lifeBeforeSuicide else { return }
        self[player].flags.remove(.godMode)
        self[player].health = 0
        causeOfDeath = .suicide
        let hit = Hit(from: player, at: .zero, damage: 100_000, cause: .suicide)
        try killPlayer(player, by: hit, damage: hit.damage, in: &engine)
    }

    /// Lets a player make a gesture (`Cmd_Wave_f`).
    ///
    /// - Parameters:
    ///   - number: Which one, from 0 to 4. Other numbers point.
    ///   - player: The player, who can't do it while ducking or busy.
    ///   - engine: What the game can ask of the server.
    private mutating func gesture(_ number: Int32, by player: EntityNumber, in engine: inout some GameEngine) {
        guard !isDucking(player, in: engine), let priority = self[player: player]?.animation.priority,
            priority <= .wave
        else { return }
        let (name, frames) =
            switch number {
            case 0: ("flipoff", PlayerFrames.flip)
            case 1: ("salute", PlayerFrames.salute)
            case 2: ("taunt", PlayerFrames.taunt)
            case 3: ("wave", PlayerFrames.wave)
            default: ("point", PlayerFrames.point)
            }
        engine.print("\(name)\n", to: player, level: .high)
        startAnimation(from: frames.lowerBound - 1, to: frames.upperBound, .wave, of: player, in: &engine)
    }
}
