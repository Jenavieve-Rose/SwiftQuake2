// SPDX-License-Identifier: GPL-2.0-or-later
// searchpath_t and FS_AddGameDirectory of id's qcommon/files.c.
import Foundation
import Quake2Foundation

/// One place in the search path (`searchpath_t`).
enum SearchElement: Sendable {
    /// An archive.
    case archive(PAKArchive)

    /// The folder of a game in a data folder or the write folder.
    case folder(DataFolder, GameFolder)

    /// The largest number of archives in a game's folder, `pak0.pak` to `pak9.pak`.
    private static let archiveCount = 10

    /// What the command `path` shows.
    var label: String {
        switch self {
        case .archive(let archive): archive.label
        case .folder(let data, let game): data.label + "/" + game.folderName
        }
    }

    /// Returns a file, if it is here.
    ///
    /// An archive knows names and no folders, so any name can be looked for in it. id's `pak0.pak` has one with `..`.
    ///
    /// - Parameter name: The file's name.
    /// - Returns: The file, or `nil`.
    func file(named name: String) -> GameFile? {
        switch self {
        case .archive(let archive): return archive.entry(named: name).map { GameFile($0, in: archive) }
        case .folder(let data, let game):
            guard name.utf8.last != UInt8(ascii: "/"), let url = data.location(of: name, in: [game.folderName])
            else { return nil }
            return GameFile(at: url, label: label + "/" + name)
        }
    }

    /// Opens the archives of a game's folder.
    ///
    /// - Parameters:
    ///   - data: The data folder.
    ///   - game: The game.
    ///   - output: Takes the messages for the console.
    /// - Returns: The archives in the order in which they are searched, the one with the highest number first.
    /// - Throws: `EngineError.fatal` if one is damaged, with its name.
    static func archives(
        in data: DataFolder, of game: GameFolder, output: inout String
    ) throws(EngineError) -> [SearchElement] {
        var archives: [SearchElement] = []
        for number in 0..<archiveCount {
            let name = "pak\(number).pak"
            let url = data.location(of: [game.folderName, name])
            let label = "\(data.label)/\(game.folderName)/\(name)"
            guard url.regularFileSize != nil else { continue }
            guard let bytes = try? Data(contentsOf: url, options: .mappedIfSafe) else {
                output += "Couldn't open \(label)\n"
                continue
            }
            do throws(MalformedDataError) {
                let archive = try PAKArchive(bytes, name: label)
                output += "Added packfile \(label) (\(archive.fileCount) files)\n"
                output += archive.faults.map { "\($0)\n" }.joined()
                archives.insert(.archive(archive), at: 0)
            } catch {
                throw .fatal(error.description)
            }
        }
        return archives
    }
}
