// SPDX-License-Identifier: GPL-2.0-or-later
// The names that id's engine writes to: CL_WriteConfiguration, CL_Record_f, Con_Dump_f, SV_WriteServerFile,
// CL_DownloadFileName and the screenshot commands.

/// The path of a file that the port may write, below the write folder.
///
/// There is one way to make each kind of file. A name can come from a server or an archive, so it is refused if it
/// could lead out of its folder on any system (bug B-2.3).
///
/// ```swift
/// let demo = try WritablePath.demo(named: "base1", in: files.game)  // baseq2/demos/base1.dm2
/// ```
public struct WritablePath: Hashable, Sendable {
    /// The names on the way from the write folder to the file, the game's folder first.
    let components: [String]

    /// The types of files that id's client asks a server for, by their folder (`CL_RequestNextDownload`).
    private static let downloadTypes: [String: Set<String>] = [
        "maps": ["bsp"],
        "models": ["md2", "sp2", "pcx"],
        "players": ["md2", "pcx", "wav"],
        "sprites": ["sp2", "pcx"],
        "sound": ["wav"],
        "pics": ["pcx"],
        "env": ["pcx", "tga"],
        "textures": ["wal"],
    ]

    /// The path as text, with `/` between the names.
    public var text: String {
        components.joined(separator: "/")
    }

    /// Creates a path from names that are known to be safe.
    ///
    /// - Parameters:
    ///   - components: The names below the game's folder.
    ///   - game: The game.
    private init(_ components: [String], in game: GameFolder) {
        self.components = [game.folderName] + components
    }

    // MARK: Kinds of files

    /// Returns the path of the player's settings, `config.cfg`.
    ///
    /// - Parameter game: The game.
    /// - Returns: The path.
    public static func configuration(in game: GameFolder) -> WritablePath {
        WritablePath(["config.cfg"], in: game)
    }

    /// Returns the path of the addresses that a server's operator has listed, `listip.cfg`.
    ///
    /// - Parameter game: The game.
    /// - Returns: The path.
    public static func addressList(in game: GameFolder) -> WritablePath {
        WritablePath(["listip.cfg"], in: game)
    }

    /// Returns the path of a demo that is recorded.
    ///
    /// - Parameters:
    ///   - name: The name that the player gave, without `.dm2`. It can have folders.
    ///   - game: The game.
    /// - Returns: The path.
    /// - Throws: ``WriteError/unsafePath(_:)`` if the name could lead elsewhere.
    public static func demo(named name: String, in game: GameFolder) throws(WriteError) -> WritablePath {
        var names = try components(of: name)
        names.append(names.removeLast() + ".dm2")
        return WritablePath(["demos"] + names, in: game)
    }

    /// Returns the path of a text file with the console's lines (`condump`).
    ///
    /// - Parameters:
    ///   - name: The name that the player gave, without `.txt`. It can have folders.
    ///   - game: The game.
    /// - Returns: The path.
    /// - Throws: ``WriteError/unsafePath(_:)`` if the name could lead elsewhere.
    public static func consoleText(named name: String, in game: GameFolder) throws(WriteError) -> WritablePath {
        var names = try components(of: name)
        names.append(names.removeLast() + ".txt")
        return WritablePath(names, in: game)
    }

    /// Returns the path of a screenshot.
    ///
    /// - Parameters:
    ///   - name: The file's name with its extension.
    ///   - game: The game.
    /// - Returns: The path.
    /// - Throws: ``WriteError/unsafePath(_:)`` if the name could lead elsewhere.
    public static func screenshot(named name: String, in game: GameFolder) throws(WriteError) -> WritablePath {
        WritablePath(["scrnshot", try single(name)], in: game)
    }

    /// Returns the path of one file of a saved game.
    ///
    /// - Parameters:
    ///   - save: The saved game's folder, such as `save1` or `current`.
    ///   - file: The file's name.
    ///   - game: The game.
    /// - Returns: The path.
    /// - Throws: ``WriteError/unsafePath(_:)`` if a name isn't a single name.
    public static func save(
        named save: String, file: String, in game: GameFolder
    ) throws(WriteError) -> WritablePath {
        WritablePath(["save", try single(save), try single(file)], in: game)
    }

    /// Returns the path of a saved game's folder.
    ///
    /// - Parameters:
    ///   - save: The folder's name, such as `save1` or `current`.
    ///   - game: The game.
    /// - Returns: The path.
    /// - Throws: ``WriteError/unsafePath(_:)`` if it isn't a single name.
    public static func saveFolder(named save: String, in game: GameFolder) throws(WriteError) -> WritablePath {
        WritablePath(["save", try single(save)], in: game)
    }

    /// Returns the path of a file that a server sends.
    ///
    /// Only what id's client asks for by itself may come: maps, models, skins, sounds, pictures and textures, each in
    /// its own folder. A server could otherwise send archives and scripts (bug B-2.2). Players' models go to the base
    /// game, as in `CL_DownloadFileName`.
    ///
    /// - Parameters:
    ///   - name: The file's name in the game, such as `maps/base1.bsp`.
    ///   - game: The game.
    /// - Returns: The path.
    /// - Throws: ``WriteError/unsafePath(_:)`` if the name could lead elsewhere, and ``WriteError/notDownloadable(_:)``
    ///   for any other kind of file.
    public static func download(named name: String, in game: GameFolder) throws(WriteError) -> WritablePath {
        let names = try components(of: name)
        let file = names[names.count - 1]
        let types = downloadTypes[names[0].lowercased()] ?? []
        guard names.count > 1, let dot = file.lastIndex(of: "."), dot > file.startIndex,
            types.contains(file[file.index(after: dot)...].lowercased())
        else { throw .notDownloadable(name) }
        return WritablePath(names, in: names[0].lowercased() == "players" ? .base : game)
    }

    /// Returns the path of a file that `q2tool` copies out of an archive.
    ///
    /// The tool writes to a folder that its user names, never to that of the game, so files of every kind may go there.
    ///
    /// - Parameters:
    ///   - name: The file's name in the archive.
    ///   - game: The game.
    /// - Returns: The path.
    /// - Throws: ``WriteError/unsafePath(_:)`` if the name could lead elsewhere.
    public static func extracted(named name: String, in game: GameFolder) throws(WriteError) -> WritablePath {
        WritablePath(try components(of: name), in: game)
    }

    /// The path that holds a download until all of it has come: the same with the extension `tmp`.
    public var temporary: WritablePath {
        var names = Array(components.dropFirst())
        let file = names.removeLast()
        names.append((file.lastIndex(of: ".").map { String(file[..<$0]) } ?? file) + ".tmp")
        return WritablePath(replacing: self, with: names)
    }

    /// Creates a path in the folder of the same game as another one.
    ///
    /// - Parameters:
    ///   - path: The other path.
    ///   - names: The names below the game's folder.
    private init(replacing path: WritablePath, with names: [String]) {
        components = path.components.prefix(1) + names
    }

    // MARK: Checks

    /// Returns the names in a path, if it is safe.
    ///
    /// - Parameter path: The path.
    /// - Returns: The names, at least one.
    /// - Throws: ``WriteError/unsafePath(_:)`` for an empty name, `.` or `..`, a backslash, a colon or a control
    ///   character, any of which means something else on one system or another.
    private static func components(of path: String) throws(WriteError) -> [String] {
        let names = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        let isSafe = names.allSatisfy { name in
            !["", ".", ".."].contains(name)
                && !name.unicodeScalars.contains { $0 == "\\" || $0 == ":" || $0.value < 32 || $0.value == 127 }
        }
        guard isSafe else { throw .unsafePath(path) }
        return names
    }

    /// Returns a name, if it is one and not a path.
    ///
    /// - Parameter name: The name.
    /// - Returns: The same name.
    /// - Throws: ``WriteError/unsafePath(_:)`` if it is a path or isn't safe.
    private static func single(_ name: String) throws(WriteError) -> String {
        guard try components(of: name).count == 1 else { throw .unsafePath(name) }
        return name
    }
}
