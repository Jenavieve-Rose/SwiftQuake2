// SPDX-License-Identifier: GPL-2.0-or-later
// FS_InitFilesystem, FS_FOpenFile and the search path of id's qcommon/files.c.
public import Quake2Commands
public import Quake2Foundation

/// The game's files, gathered from archives and folders and found by name (`files.c`).
///
/// The search path has the places where a file can be. In each game's folder the archives come first, `pak9.pak`
/// before `pak0.pak`, then the files that the port has written, then the loose ones. A mission pack or a mod comes
/// before the base game, and the player's data folder before a second one. The first place that has a file wins.
///
/// It is a value: a copy can be read on another thread while the game goes on.
///
/// ```swift
/// var files = try GameFileSystem(folders, interpreter: &interpreter)
/// let palette = try files.file(named: "pics/colormap.pcx")?.contents()
/// ```
public struct GameFileSystem: Sendable {
    /// Where the files come from and go to.
    public let folders: GameFolders

    /// The game that is on top of the search path, whose folder takes what is written (`fs_gamedir`).
    public internal(set) var game = GameFolder.base

    /// The places of the current game, or none for the base game, in the order in which they are searched.
    var gameElements: [SearchElement] = []

    /// The places of the base game, which are searched after those (`fs_base_searchpaths`).
    private(set) var baseElements: [SearchElement] = []

    /// The names that lead somewhere else, the newest first (`fs_links`).
    var links: [FileLink] = []

    /// What was printed since the owner last asked.
    var output = ""

    /// Starts the file system.
    ///
    /// - Parameters:
    ///   - folders: Where the files are.
    ///   - game: The game.
    /// - Throws: `EngineError.fatal` if an archive is damaged, with its name.
    public init(_ folders: GameFolders, game: GameFolder = .base) throws(EngineError) {
        self.folders = folders
        baseElements = try mount(.base)
        try select(game)
    }

    /// Starts the file system with the game that the variable `game` names (`FS_InitFilesystem`).
    ///
    /// - Parameters:
    ///   - folders: Where the files are.
    ///   - interpreter: The console, whose variables `game` and `gamedir` are made or brought up to date.
    /// - Throws: `EngineError.fatal` if an archive is damaged, with its name.
    public init<Handler>(
        _ folders: GameFolders, interpreter: inout CommandInterpreter<Handler>
    ) throws(EngineError) {
        interpreter.variables.register("game", default: "", flags: [.latch, .serverInfo])
        let game = GameFolder(interpreter.variables["game"]?.text ?? "")
        try self.init(folders, game: game ?? .base)
        if game == nil { output += Self.refusedGameMessage }
        setGameVariables(in: &interpreter.variables)
    }

    /// Takes what the file system has printed for the console.
    ///
    /// - Returns: The text with its line ends, or an empty string.
    public mutating func takeOutput() -> String {
        defer { output = "" }
        return output
    }

    // MARK: Finding files

    /// The search path, from the first place to the last.
    var elements: [SearchElement] {
        gameElements + baseElements
    }

    /// The archives, from the first that is searched to the last.
    public var archives: [PAKArchive] {
        elements.compactMap { if case .archive(let archive) = $0 { archive } else { nil } }
    }

    /// Finds a file (`FS_FOpenFile`).
    ///
    /// A link comes before every other place, even if it leads nowhere. Archives take any case; a folder is as strict
    /// as the disk that it is on.
    ///
    /// - Parameter name: The file's name, with `/` between folders.
    /// - Returns: The file, or `nil` if there is none or the name leads out of the game's folders.
    public func file(named name: String) -> GameFile? {
        if let link = links.first(where: { $0.applies(to: name) }) { return link.file(for: name, in: folders) }
        for element in elements {
            if let file = element.file(named: name) { return file }
        }
        return nil
    }

    /// Returns what id's code prints when it looks for a file and the variable `developer` is on.
    ///
    /// - Parameter name: The file's name.
    /// - Returns: The message, or an empty string for a link that leads nowhere.
    public func lookupMessage(for name: String) -> String {
        let isLinked = links.contains { $0.applies(to: name) }
        guard let file = file(named: name) else { return isLinked ? "" : "FindFile: can't find \(name)\n" }
        if isLinked { return "link file: \(file.label)\n" }
        return file.isInArchive ? "PackFile: \(file.label) : \(name)\n" : "FindFile: \(file.label)\n"
    }

    /// Reads many files, side by side if that is asked for.
    ///
    /// - Parameters:
    ///   - names: The files' names.
    ///   - execution: Whether to read them side by side.
    /// - Returns: The contents in the order of the names, with `nil` for a file that doesn't exist.
    /// - Throws: `EngineError.fatal` for the first file that the disk doesn't give.
    public func contents(
        of names: [String], execution: StageExecution
    ) async throws(EngineError) -> [[UInt8]?] {
        try await execution.map(names) { name throws(EngineError) in try file(named: name)?.contents() }
    }

    // MARK: Mounting

    /// Puts a game on top of the base game.
    ///
    /// - Parameter game: The game.
    /// - Throws: `EngineError.fatal` if one of its archives is damaged, with the archive's name.
    mutating func select(_ game: GameFolder) throws(EngineError) {
        gameElements = []
        self.game = game
        if game != .base { gameElements = try mount(game) }
    }

    /// Opens the folders and archives of a game (`FS_AddGameDirectory`).
    ///
    /// - Parameter game: The game.
    /// - Returns: Its places in the order in which they are searched.
    /// - Throws: `EngineError.fatal` if an archive is damaged, with its name.
    private mutating func mount(_ game: GameFolder) throws(EngineError) -> [SearchElement] {
        var last: [SearchElement] = []
        if let disc = folders.disc {
            last = try SearchElement.archives(in: disc, of: game, output: &output) + [.folder(disc, game)]
        }
        var first = try SearchElement.archives(in: folders.data, of: game, output: &output)
        if let writable = folders.writable { first.append(.folder(writable.folder, game)) }
        return first + [.folder(folders.data, game)] + last
    }
}
