// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

/// One of the retail demos: the messages that a server once sent, each with its length in front of it.
///
/// ```swift
/// let demo = try DemoFile(named: "demos/demo1.dm2", of: "baseq2")
/// demo.messages.count  // 696
/// ```
struct DemoFile {
    /// The messages in the order in which they came.
    let messages: [[UInt8]]

    /// The eight demos on the three CDs, with the protocol that each was recorded in.
    static let retail: [(name: String, game: String, version: Int32)] = [
        ("demos/demo1.dm2", "baseq2", 26), ("demos/demo2.dm2", "baseq2", 26),
        ("demos/xdemo1.dm2", "xatrix", 32), ("demos/xdemo2.dm2", "xatrix", 32), ("demos/xdemo3.dm2", "xatrix", 32),
        ("demos/demo1.dm2", "rogue", 34), ("demos/demo2.dm2", "rogue", 34), ("demos/demo3.dm2", "rogue", 34),
    ]

    /// Reads a demo from the player's archives.
    ///
    /// - Parameters:
    ///   - name: Its name in the archive.
    ///   - game: The folder of the game that it belongs to.
    /// - Throws: An error if it isn't there, or isn't a demo.
    init(named name: String, of game: String) throws {
        let stage = try RetailData.installed.get().staged()
        let folder = try #require(GameFolder(game == "baseq2" ? "" : game))
        let files = try GameFileSystem(GameFolders(data: stage.url), game: folder)
        var data = BinaryReader(try #require(files.file(named: name)).contents(), file: name)
        var messages: [[UInt8]] = []
        while true {
            let length = try data.readInteger(as: Int32.self)
            if length == -1 { break }
            messages.append(Array(try data.readBytes(Int(length))))
        }
        self.messages = messages
    }
}
