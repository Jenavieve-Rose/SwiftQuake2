// SPDX-License-Identifier: GPL-2.0-or-later
// DeathmatchScoreboardMessage, Cmd_Score_f, HelpComputer and Cmd_Help_f of id's game/p_hud.c, and Cmd_Inven_f and
// Cmd_PutAway_f of g_cmds.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: The scoreboard

    /// How many players the scoreboard shows.
    private static let scoreboardSize = 12

    /// How many characters of a scoreboard are sent.
    private static let scoreboardLimit = 1024

    /// Sends a player the scoreboard (`DeathmatchScoreboardMessage`).
    ///
    /// - Parameters:
    ///   - player: The player, who is marked in it.
    ///   - killer: Whoever killed the player last, who is marked too; or `nil`.
    ///   - isReliable: Whether it must arrive.
    ///   - engine: What the game can ask of the server.
    func sendScoreboard(
        to player: EntityNumber, killer: EntityNumber?, isReliable: Bool, in engine: inout some GameEngine
    ) {
        var text = ""
        scores: for (place, other) in ranking(in: engine).prefix(Self.scoreboardSize).enumerated() {
            guard let visit = self[player: other]?.visit else { continue }
            // id's code loads this picture, though it never draws it.
            _ = engine.imageIndex(named: "i_fixme")
            let x = place >= 6 ? 160 : 0
            let y = 32 + 32 * (place % 6)
            let ping = engine[player: other]?.ping ?? 0
            let minutes = (level.frameNumber - visit.enterFrame) / 600
            var entries = ["client \(x) \(y) \(other.index - 1) \(visit.score) \(ping) \(minutes) "]
            if other == player || other == killer {
                entries.insert("xv \(x + 32) yv \(y) picn \(other == player ? "tag1" : "tag2") ", at: 0)
            }
            for entry in entries {
                if text.utf8.count + entry.utf8.count > Self.scoreboardLimit { break scores }
                text += entry
            }
        }
        engine.send(.layout(text), toPlayer: player, isReliable: isReliable)
    }

    /// Returns the players who play, those with the most points first.
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Returns: The players. Of those with the same points, the one with the lower number comes first.
    private func ranking(in engine: borrowing some GameEngine) -> [EntityNumber] {
        var ranking: [(player: EntityNumber, score: Int32)] = []
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse, let visit = self[player: player]?.visit,
                !visit.isSpectator
            else { continue }
            let place = ranking.firstIndex { visit.score > $0.score } ?? ranking.count
            ranking.insert((player, visit.score), at: place)
        }
        return ranking.map(\.player)
    }

    /// Shows a player the scoreboard, or takes it away (`Cmd_Score_f`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func switchScoreboard(of player: EntityNumber, in engine: inout some GameEngine) {
        self[player: player]?.panels.subtract([.inventory, .help])
        guard engine.isDeathmatch || engine.isCooperative else { return }
        if self[player: player]?.panels.contains(.scores) == true {
            self[player: player]?.panels.remove(.scores)
            return
        }
        self[player: player]?.panels.insert(.scores)
        let killer = engine.entity(self[player].enemy)
        sendScoreboard(to: player, killer: killer, isReliable: true, in: &engine)
    }

    // MARK: The help computer

    /// Shows a player the help computer, or takes it away; in a deathmatch, the scoreboard (`Cmd_Help_f`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func switchHelp(of player: EntityNumber, in engine: inout some GameEngine) {
        if engine.isDeathmatch { return switchScoreboard(of: player, in: &engine) }
        guard let record = self[player: player] else { return }
        self[player: player]?.panels.subtract([.inventory, .scores])
        if record.panels.contains(.help),
            record.belongings.toldObjectiveChanges == session.objectiveChangeCount
        {
            self[player: player]?.panels.remove(.help)
            return
        }
        self[player: player]?.panels.insert(.help)
        self[player: player]?.belongings.objectiveBlinks = 0
        engine.send(.layout(helpText(in: engine)), toPlayer: player, isReliable: true)
    }

    /// Returns the layout of the help computer (`HelpComputer`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Returns: The layout.
    private func helpText(in engine: borrowing some GameEngine) -> String {
        let skill =
            switch engine.value(of: "skill") {
            case 0: "easy"
            case 1: "medium"
            case 2: "hard"
            default: "hard+"
            }
        let killed = level.killedMonsterCount.padded(to: 3)
        let monsters = level.monsterCount.padded(to: 3)
        let goals = "\(level.reachedGoalCount)/\(level.goalCount)"
        let secrets = "\(level.foundSecretCount)/\(level.secretCount)"
        let text =
            "xv 32 yv 8 picn help " + "xv 202 yv 12 string2 \"\(skill)\" "
            + "xv 0 yv 24 cstring2 \"\(level.title)\" " + "xv 0 yv 54 cstring2 \"\(session.primaryObjective)\" "
            + "xv 0 yv 110 cstring2 \"\(session.secondaryObjective)\" "
            + "xv 50 yv 164 string2 \" kills     goals    secrets\" "
            + "xv 50 yv 172 string2 \"\(killed)/\(monsters)     \(goals)       \(secrets)\" "
        return text.cut(to: 1023)
    }

    // MARK: The inventory

    /// Shows a player all that the player carries, or takes the list away (`Cmd_Inven_f`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func switchInventory(of player: EntityNumber, in engine: inout some GameEngine) {
        self[player: player]?.panels.subtract([.scores, .help])
        guard let record = self[player: player] else { return }
        if record.panels.contains(.inventory) {
            self[player: player]?.panels.remove(.inventory)
            return
        }
        self[player: player]?.panels.insert(.inventory)
        let counts = record.belongings.inventory.map { Int16(truncatingIfNeeded: $0) }
        engine.send(.inventory(counts), toPlayer: player, isReliable: true)
    }
}

extension Int32 {
    /// Returns the number as text with spaces or zeros in front (`%3i` and `%02i`).
    ///
    /// ```swift
    /// Int32(7).padded(to: 3)  // "  7"
    /// ```
    ///
    /// - Parameters:
    ///   - width: How many characters the text has at least.
    ///   - filler: What is put in front.
    /// - Returns: The text.
    func padded(to width: Int, with filler: Character = " ") -> String {
        let digits = String(self)
        return String(repeating: filler, count: Swift.max(0, width - digits.count)) + digits
    }
}

extension String {
    /// Returns the beginning of a text that holds a byte in each character.
    ///
    /// - Parameter limit: How many bytes are kept.
    /// - Returns: The text itself if it isn't longer.
    func cut(to limit: Int) -> String {
        String(String.UnicodeScalarView(unicodeScalars.prefix(limit)))
    }
}
