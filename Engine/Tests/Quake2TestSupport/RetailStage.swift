// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation

extension RetailData {
    /// Makes a data folder that holds id's archives and nothing else, but for the loose media beside them.
    ///
    /// The player's own folder may also hold loose copies and other people's files, which would come into the
    /// search path. The new folder has symbolic links, so nothing is copied.
    ///
    /// ```swift
    /// let stage = try RetailData.installed.get().staged(media: ["video", "music"])
    /// ```
    ///
    /// - Parameter media: The folders to add to each game, such as `video`. One that doesn't exist is left out.
    /// - Returns: The folder, which has to be kept while it is used.
    /// - Throws: A Foundation error if a link can't be made.
    public func staged(media: [String] = []) throws -> TemporaryFolder {
        let stage = try TemporaryFolder()
        for archive in archives { try stage.link(archive.path, to: url(of: archive.path)) }
        for game in Set(archives.map { $0.path.split(separator: "/")[0] }) {
            for name in media {
                let folder = url(of: "\(game)/\(name)")
                if FileManager.default.fileExists(atPath: folder.path(percentEncoded: false)) {
                    try stage.link("\(game)/\(name)", to: folder)
                }
            }
        }
        return stage
    }
}
