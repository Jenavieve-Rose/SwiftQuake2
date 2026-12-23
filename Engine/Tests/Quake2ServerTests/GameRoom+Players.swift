// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Quake2Networking
import Testing

@testable import Quake2Game
@testable import Quake2Server

extension GameRoom {
    /// The keys of a place where players begin.
    ///
    /// - Parameters:
    ///   - x: How far it is from the room's left wall.
    ///   - name: The class: `info_player_start` or `info_player_deathmatch`.
    /// - Returns: The keys.
    nonisolated static func start(at x: Int = 32, _ name: String = "info_player_start") -> [String: String] {
        ["classname": name, "origin": "\(x) 32 32"]
    }

    /// Lets a player join, or come along into a new level.
    ///
    /// - Parameters:
    ///   - index: The player's number, from 1.
    ///   - settings: What the player has set, as `\name\value` pairs.
    /// - Returns: The player's entity.
    /// - Throws: An error if the game turns the player away.
    @discardableResult
    func enter(_ index: Int = 1, settings: String = #"\name\Visitor\skin\male/grunt"#) throws -> EntityNumber {
        let player = try #require(EntityNumber(index))
        try change { world, engine in
            if world[player: player]?.belongings.isConnected != true {
                var userInfo = InfoString(text: settings)
                let mayJoin = world.connect(player, settings: &userInfo, in: &engine)
                try #require(mayJoin)
            }
            try world.begin(player, in: &engine)
        }
        return player
    }

    /// Carries out a command that a player typed.
    ///
    /// - Parameters:
    ///   - text: The command.
    ///   - player: The player.
    /// - Returns: What the game told the player since the last command, with the bytes of the messages around it.
    /// - Throws: An error if the level ends.
    @discardableResult
    func type(_ text: String, by player: EntityNumber) throws -> String {
        let place = player.index - 1
        server.engine.clients[place].channel.reliable.removeAll()
        server.engine.commandLine = CommandLine(text)
        try change { world, engine in try world.runCommand(of: player, in: &engine) }
        return String(latin1: Array(server.engine.clients[place].channel.reliable.bytes))
    }

    /// Kills a player at once.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - killer: Who did it, or `nil` for the map.
    ///   - cause: How.
    /// - Throws: An error if the level ends.
    func kill(_ player: EntityNumber, by killer: EntityNumber? = nil, cause: CauseOfDeath = .unknown) throws {
        try change { world, engine in
            var hit = Hit(from: killer ?? .world, at: .zero, damage: 100_000, options: .ignoresProtection, cause: cause)
            hit.attacker = killer ?? .world
            try world.hurt(player, by: hit, in: &engine)
        }
    }
}
