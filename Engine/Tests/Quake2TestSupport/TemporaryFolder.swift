// SPDX-License-Identifier: GPL-2.0-or-later
public import Foundation

/// A folder made for one test, and deleted with everything in it when the test lets go of it.
///
/// ```swift
/// let folder = try TemporaryFolder()
/// try folder.write("echo hello", to: "baseq2/autoexec.cfg")
/// ```
public final class TemporaryFolder: Sendable {
    /// The folder's location, which has no symbolic link in it.
    public let url: URL

    /// Creates an empty folder.
    ///
    /// - Throws: A Foundation error if it can't be made.
    public init() throws {
        let place = FileManager.default.temporaryDirectory
            .appending(path: "SwiftQuake2Tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        let path = try place.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath
        url = URL(filePath: path ?? place.path(percentEncoded: false), directoryHint: .isDirectory)
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    /// Returns the location of something in the folder.
    ///
    /// - Parameter path: A path below the folder.
    /// - Returns: The location, whether or not there is anything.
    public func location(_ path: String) -> URL {
        url.appending(path: path)
    }

    /// Writes a file, and makes the folders that it needs.
    ///
    /// - Parameters:
    ///   - bytes: The contents.
    ///   - path: The file's path below the folder.
    /// - Throws: A Foundation error if it can't be written.
    public func write(_ bytes: [UInt8], to path: String) throws {
        let file = location(path)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(bytes).write(to: file)
    }

    /// Writes a text file, and makes the folders that it needs.
    ///
    /// - Parameters:
    ///   - text: The contents.
    ///   - path: The file's path below the folder.
    /// - Throws: A Foundation error if it can't be written.
    public func write(_ text: String, to path: String) throws {
        try write(Array(text.utf8), to: path)
    }

    /// Makes a symbolic link, and the folders that it needs.
    ///
    /// - Parameters:
    ///   - path: The link's path below the folder.
    ///   - target: What it points at.
    /// - Throws: A Foundation error if it can't be made.
    public func link(_ path: String, to target: URL) throws {
        let link = location(path)
        try FileManager.default.createDirectory(
            at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
    }

    /// The path of every file in the folder, in the order of their bytes.
    ///
    /// - Complexity: O(*n* log *n*), where *n* is the number of files.
    public var files: [String] {
        let all = FileManager.default.subpaths(atPath: url.path(percentEncoded: false)) ?? []
        return all.filter { !location($0).hasDirectoryPath && !isFolder($0) }.sorted()
    }

    /// Returns whether a path leads to a folder.
    ///
    /// - Parameter path: A path below the folder.
    /// - Returns: `true` for a folder itself, and `false` for a link to one.
    private func isFolder(_ path: String) -> Bool {
        (try? location(path).resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }
}
