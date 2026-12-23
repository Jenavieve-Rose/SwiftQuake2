// SPDX-License-Identifier: GPL-2.0-or-later
// filelink_t and FS_Link_f of id's qcommon/files.c.
import Foundation
import Quake2Foundation

/// A rule that sends every name with a certain start somewhere else (`filelink_t`).
///
/// The command `link` makes them, for work on files that lie in another folder. A server can send that command, so a
/// link never leads out of the game's folders (bug B-2.4).
struct FileLink: Sendable {
    /// The start of the names, in its own case.
    let start: String

    /// What takes the place of the start: a path from the data folder, or a whole path into one of the folders.
    var target: String

    /// Returns whether the link is for a name.
    ///
    /// - Parameter name: A file's name.
    /// - Returns: `true` if the name begins as the link says.
    func applies(to name: String) -> Bool {
        name.utf8.starts(with: start.utf8)
    }

    /// Returns the file that a name leads to.
    ///
    /// - Parameters:
    ///   - name: A name that the link is for.
    ///   - folders: The game's folders.
    /// - Returns: The file, or `nil` if there is none or it lies outside the folders.
    func file(for name: String, in folders: GameFolders) -> GameFile? {
        let path = target + String(latin1: name.latin1Bytes.dropFirst(start.latin1Bytes.count))
        guard path.utf8.last != UInt8(ascii: "/"), let url = Self.location(of: path, in: folders) else { return nil }
        return GameFile(at: url, label: path)
    }

    /// Returns the place that a link's target stands for.
    ///
    /// - Parameters:
    ///   - path: The target, with or without the rest of a name.
    ///   - folders: The game's folders.
    /// - Returns: The place, or `nil` if it lies outside the folders.
    static func location(of path: String, in folders: GameFolders) -> URL? {
        guard let first = path.first, first == "/" || first == "\\" else {
            // On Windows a colon after the first letter means another disk.
            return path.dropFirst().first == ":" ? nil : folders.data.location(of: path)
        }
        guard let names = DataFolder.resolve(path, from: []) else { return nil }
        for folder in folders.all where names.starts(with: folder.components) {
            return folder.location(of: names.dropFirst(folder.components.count))
        }
        return nil
    }
}
