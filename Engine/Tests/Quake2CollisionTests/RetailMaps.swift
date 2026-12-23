// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Collision
import Quake2FileSystem
import Quake2TestSupport
import Testing

/// The maps of the player's archives, ready for traces.
///
/// ```swift
/// let map = try RetailMaps().map(named: "maps/base1.bsp", of: "baseq2")
/// ```
struct RetailMaps {
    /// The archives in the order of the captures.
    static let archives = ["baseq2/pak0", "baseq2/pak1", "baseq2/pak2", "xatrix/pak0", "rogue/pak0"]

    /// The folder with links to the archives.
    private let stage: TemporaryFolder

    /// Makes the folder.
    ///
    /// - Throws: An error if there is no retail data.
    init() throws {
        stage = try RetailData.installed.get().staged()
    }

    /// Reads a map.
    ///
    /// - Parameters:
    ///   - name: The map's file.
    ///   - game: `baseq2` or the folder of a mission pack.
    /// - Returns: The map as it is in the file.
    /// - Throws: An error if there is no such map or it is damaged.
    func file(named name: String, of game: String) throws -> BSPFile {
        let folder = try #require(GameFolder(game == "baseq2" ? "" : game))
        let files = try GameFileSystem(GameFolders(data: stage.url), game: folder)
        return try BSPFile(try #require(files.file(named: name)).contents(), name: name)
    }

    /// Returns the names of a map's surfaces as `csurface_t` has them, cut to 15 characters.
    ///
    /// - Parameter file: The map.
    /// - Returns: The names by texture.
    static func surfaceNames(of file: BSPFile) -> [[UInt8]] {
        file.textures.map { Array($0.name.utf8.prefix(15)) }
    }
}
