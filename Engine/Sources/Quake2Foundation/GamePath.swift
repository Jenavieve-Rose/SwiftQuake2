// SPDX-License-Identifier: GPL-2.0-or-later
// The path functions of id's game/q_shared.c that the engine calls.

/// Functions on the names of game files, which use `/` on every system.
///
/// ```swift
/// GamePath.removingExtension("players/male/grunt.pcx")  // "players/male/grunt"
/// ```
public enum GamePath {
    /// Returns a path up to its first dot, wherever that is (`COM_StripExtension`).
    ///
    /// - Parameter path: The path.
    /// - Returns: The path without an extension. A dot in a folder's name cuts it there.
    public static func removingExtension(_ path: String) -> String {
        String(path.prefix { $0 != "." })
    }

    /// Returns the folder of a path (`COM_FilePath`).
    ///
    /// - Parameter path: The path.
    /// - Returns: Everything in front of the last `/`, or an empty string if there is none.
    public static func directory(of path: String) -> String {
        guard let slash = path.lastIndex(of: "/") else { return "" }
        return String(path[..<slash])
    }
}
