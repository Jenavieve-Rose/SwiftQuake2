// SPDX-License-Identifier: GPL-2.0-or-later
import CryptoKit
import Foundation
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

/// The files of the player's archives, as the reference's captures go through them.
///
/// ```swift
/// for file in try await RetailAssets().files(in: "baseq2/pak0", extension: "pcx") { decode(file) }
/// ```
struct RetailAssets {
    /// A file with its contents.
    struct File: Sendable {
        /// The name as the archive's directory gives it.
        let name: String

        /// The contents.
        let bytes: [UInt8]
    }

    /// The archives in the order of the captures.
    static let archives = ["baseq2/pak0", "baseq2/pak1", "baseq2/pak2", "xatrix/pak0", "rogue/pak0"]

    /// The folder with links to the archives and the cinematics.
    private let stage: TemporaryFolder

    /// Makes the folder.
    ///
    /// - Throws: An error if there is no retail data.
    init() throws {
        stage = try RetailData.installed.get().staged(media: ["video", "music"])
    }

    /// Starts the file system.
    ///
    /// - Parameter game: `baseq2` or the folder of a mission pack.
    /// - Returns: The file system.
    /// - Throws: An error if the archives can't be mounted.
    func fileSystem(for game: String) throws -> GameFileSystem {
        let folder = try #require(GameFolder(game == "baseq2" ? "" : game))
        return try GameFileSystem(GameFolders(data: stage.url), game: folder)
    }

    /// Reads all files of one kind that an archive lists.
    ///
    /// They are looked up by name, so a newer archive of the same game can replace one, as in the game.
    ///
    /// - Parameters:
    ///   - archive: The archive's path without its extension.
    ///   - fileExtension: The extension of the kind, without the dot.
    /// - Returns: The files in the archive's order.
    /// - Throws: An error if a file can't be read.
    func files(in archive: String, extension fileExtension: String) async throws -> [File] {
        let files = try fileSystem(for: String(archive.prefix { $0 != "/" }))
        let source = try #require(files.archives.first { $0.label.hasSuffix("/\(archive).pak") })
        let names = source.names.filter { $0.lowercasedASCII.hasSuffix(".\(fileExtension)") }
        let contents = try await files.contents(of: names, execution: .parallel)
        return try zip(names, contents).map { File(name: $0, bytes: try #require($1)) }
    }
}

/// The digest of everything that a decoder gave, in the order in which the reference's program adds it.
///
/// ```swift
/// var digest = AssetDigest()
/// digest.add(name)
/// digest.add(bytes)
/// digest.text  // 64 hexadecimal digits
/// ```
struct AssetDigest {
    /// The hash so far.
    private var hash = SHA256()

    /// Adds a text without a zero after it.
    ///
    /// - Parameter text: The text.
    mutating func add(_ text: String) {
        hash.update(data: text.latin1Bytes)
    }

    /// Adds bytes.
    ///
    /// - Parameter bytes: The bytes.
    mutating func add(_ bytes: [UInt8]) {
        hash.update(data: bytes)
    }

    /// Adds numbers as 32-bit integers, lowest byte first.
    ///
    /// - Parameter numbers: The numbers.
    mutating func add(_ numbers: Int...) {
        var builder = ByteBuilder()
        for number in numbers { builder.append(Int32(truncatingIfNeeded: number)) }
        hash.update(data: builder.bytes)
    }

    /// The digest as 64 lower-case hexadecimal digits.
    var text: String {
        hash.finalize().map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
    }
}
