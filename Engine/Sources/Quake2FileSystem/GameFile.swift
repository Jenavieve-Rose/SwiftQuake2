// SPDX-License-Identifier: GPL-2.0-or-later
// FS_FOpenFile, FS_Read and FS_LoadFile of id's qcommon/files.c.
public import Foundation
public import Quake2Foundation

/// A file that the search path has found, in an archive or loose on the disk.
///
/// ```swift
/// if let map = files.file(named: "maps/base1.bsp") { load(try map.contents()) }
/// ```
public struct GameFile: Sendable {
    /// Where the bytes are.
    enum Storage: Sendable {
        /// In an archive.
        case archive(PAKArchive, PAKArchive.Entry)

        /// In a file of their own.
        case loose(URL)
    }

    /// Where the bytes are.
    private let storage: Storage

    /// The name of the archive, or the path of a loose file, for messages.
    public let label: String

    /// The length of the file in bytes.
    public let byteCount: Int

    /// Creates a file in an archive.
    ///
    /// - Parameters:
    ///   - entry: The file's place.
    ///   - archive: The archive.
    init(_ entry: PAKArchive.Entry, in archive: PAKArchive) {
        storage = .archive(archive, entry)
        label = archive.label
        byteCount = entry.range.count
    }

    /// Creates a loose file, or `nil` if there is none or it is a folder or a device.
    ///
    /// - Parameters:
    ///   - url: The file's place.
    ///   - label: Its path for messages.
    init?(at url: URL, label: String) {
        guard let size = url.regularFileSize else { return nil }
        storage = .loose(url)
        self.label = label
        byteCount = size
    }

    /// A Boolean value that indicates whether the file lies in an archive (`file_from_pak`).
    public var isInArchive: Bool {
        if case .archive = storage { true } else { false }
    }

    /// Reads the file.
    ///
    /// - Returns: All of its bytes.
    /// - Throws: `EngineError.fatal` if the disk doesn't give them.
    public func contents() throws(EngineError) -> [UInt8] {
        switch storage {
        case .archive(let archive, let entry): return archive.contents(of: entry)
        case .loose(let url):
            guard let data = try? Data(contentsOf: url) else { throw .fatal("Couldn't read \(label)") }
            return [UInt8](data)
        }
    }
}
