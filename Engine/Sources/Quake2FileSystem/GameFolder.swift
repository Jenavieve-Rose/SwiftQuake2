// SPDX-License-Identifier: GPL-2.0-or-later
// The check of FS_SetGamedir in id's qcommon/files.c.

/// The folder of a game: `baseq2`, a mission pack's or a mod's.
///
/// Its name is one folder's and never a path, so a server or a script that changes the game can't lead anywhere else.
///
/// ```swift
/// GameFolder("xatrix")?.folderName  // "xatrix"
/// GameFolder("../x")                // nil
/// ```
public struct GameFolder: Hashable, Sendable {
    /// The base game's folder (`BASEDIRNAME`), which is below every other game's in the search path.
    public static let base = GameFolder(checkedName: "baseq2")

    /// The folder's name.
    public let folderName: String

    /// Creates a folder from a name that is known to be one.
    ///
    /// - Parameter checkedName: The name.
    private init(checkedName: String) {
        folderName = checkedName
    }

    /// Creates a folder from the value of the variable `game`, or `nil` if it is a path or can't be a folder's name.
    ///
    /// - Parameter name: The value. An empty one means the base game.
    public init?(_ name: String) {
        guard !name.contains(".."), name != ".",
            !name.unicodeScalars.contains(where: { "/\\:".unicodeScalars.contains($0) || $0.value < 32 })
        else { return nil }
        self = name.isEmpty ? .base : GameFolder(checkedName: name)
    }

    /// The value of the variables `game` and `gamedir` for this game, which is empty for the base game.
    public var variableText: String {
        self == .base ? "" : folderName
    }
}
