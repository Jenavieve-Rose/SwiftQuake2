// SPDX-License-Identifier: GPL-2.0-or-later
// What SV_WriteServerFile and SV_WriteLevelFile of id's server/sv_ccmds.c put into their files.
import Foundation
import Quake2Commands
import Quake2Foundation
import Quake2Game

/// The file of a saved game that says which level goes on, with what settings and which players.
///
/// ```swift
/// let saved = SavedServer<BaseGame>(
///     title: "Outer Base", isAutosave: false, date: .now, mapCommand: "base1", settings: [:], session: session)
/// ```
struct SavedServer<Game: GameModule>: Codable, Sendable {
    /// The level's name for people.
    var title: String

    /// Whether the server saved by itself, when the players came to the level.
    var isAutosave: Bool

    /// When the game was saved.
    var date: Date

    /// What stood behind the command that led to the level (`mapcmd`).
    var mapCommand: String

    /// The settings that only a new game takes over, by their names.
    var settings: [String: String]

    /// What the game keeps for all levels.
    var session: Game.SessionSave

    /// A Boolean value that indicates whether the level and the settings can be used.
    ///
    /// id's code set whatever variable a file named (bug B-9.19). Here only the settings of a game may come, and no
    /// text that would end the quotes around it in a command.
    var isSafe: Bool {
        let map = MapString(mapCommand)
        return map.fits && !map.level.isEmpty && mapCommand.isMapCommand
            && settings.allSatisfy { ServerVariables.savedNames.contains($0.key) && $0.value.isPlainText }
    }
}

/// The file of a saved game that holds one level.
///
/// ```swift
/// let saved = SavedMap<BaseGame>(texts: engine.configStrings, doors: Data(engine.areas.savedState), level: level)
/// ```
struct SavedMap<Game: GameModule>: Codable, Sendable {
    /// The texts that every client has.
    var texts: ConfigStrings

    /// Which doors between areas are open, as `AreaConnections` gives them.
    var doors: Data

    /// The level itself.
    var level: Game.LevelSave
}
