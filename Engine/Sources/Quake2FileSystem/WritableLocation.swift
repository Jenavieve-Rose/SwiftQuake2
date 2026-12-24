// SPDX-License-Identifier: GPL-2.0-or-later
// FS_CreatePath and the calls of fopen for writing in id's engine.
import Darwin
public import Foundation
import System

/// The one folder that the port writes to: settings, saved games, demos, screenshots and downloads.
///
/// It is never the player's data folder. Inside, it has a folder for each game, as the data folder does. What can be
/// written there is what ``WritablePath`` can name, and no symbolic link is followed on the way.
///
/// ```swift
/// let location = try WritableLocation(applicationSupport, dataFolders: [data])
/// try location.write(settings, to: .configuration(in: .base))
/// ```
public struct WritableLocation: Sendable {
    /// The folder, with no symbolic link in its path.
    let folder: DataFolder

    /// Opens the write folder, and makes it if it doesn't exist.
    ///
    /// - Parameters:
    ///   - root: The folder's place.
    ///   - dataFolders: The folders that must never be written to.
    /// - Throws: ``WriteError/insideGameData`` if the folder is one of these, in one or around one, and
    ///   ``WriteError/disk(path:reason:)`` if it can't be made.
    public init(_ root: URL, dataFolders: [URL]) throws(WriteError) {
        let names = Self.canonicalComponents(of: root)
        let isApart = dataFolders.map(Self.canonicalComponents).allSatisfy { data in
            // Most disks ignore case, so names that differ in nothing else count as the same.
            !zip(names, data).allSatisfy { $0.lowercased() == $1.lowercased() }
        }
        guard isApart else { throw .insideGameData }
        let place = URL(filePath: "/" + names.joined(separator: "/"), directoryHint: .isDirectory)
        do {
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        } catch {
            throw .disk(path: place.path(percentEncoded: false), reason: error.localizedDescription)
        }
        folder = DataFolder(place)
    }

    // MARK: Files

    /// Writes a file, in place of the one that is there.
    ///
    /// - Parameters:
    ///   - bytes: The contents.
    ///   - path: The file. The folders on the way are made.
    /// - Throws: ``WriteError/disk(path:reason:)`` if it can't be written, or a symbolic link is in the way.
    public func write(_ bytes: some Sequence<UInt8>, to path: WritablePath) throws(WriteError) {
        try makeFolder(of: path)
        try write(bytes, to: path, options: .truncate)
    }

    /// Adds to the end of a file, and makes it if it doesn't exist.
    ///
    /// - Parameters:
    ///   - bytes: What to add.
    ///   - path: The file. The folders on the way are made.
    /// - Throws: ``WriteError/disk(path:reason:)`` if it can't be written, or a symbolic link is in the way.
    public func append(_ bytes: some Sequence<UInt8>, to path: WritablePath) throws(WriteError) {
        try makeFolder(of: path)
        try write(bytes, to: path, options: .append)
    }

    /// Reads a file that the port wrote.
    ///
    /// - Parameter path: The file.
    /// - Returns: The contents, or `nil` if there is no such file.
    /// - Throws: ``WriteError/disk(path:reason:)`` if it can't be read, or a symbolic link is in the way.
    public func contents(of path: WritablePath) throws(WriteError) -> [UInt8]? {
        do {
            let descriptor = try FileDescriptor.open(filePath(path.components), .readOnly, options: .noLinks)
            let handle = FileHandle(fileDescriptor: descriptor.rawValue, closeOnDealloc: true)
            return [UInt8](try handle.readToEnd() ?? Data())
        } catch Errno.noSuchFileOrDirectory {
            return nil
        } catch {
            throw failure(path, error)
        }
    }

    /// Returns the names of everything in a folder, in the order of the alphabet.
    ///
    /// - Parameter path: The folder.
    /// - Returns: The names, or none if there is no such folder.
    /// - Throws: ``WriteError/disk(path:reason:)`` if it can't be read, or a symbolic link is in the way.
    public func names(in path: WritablePath) throws(WriteError) -> [String] {
        do {
            try FileDescriptor.open(filePath(path.components), .readOnly, options: [.directory, .noLinks]).close()
            let place = folder.location(of: path.components).path(percentEncoded: false)
            return try FileManager.default.contentsOfDirectory(atPath: place).sorted()
        } catch Errno.noSuchFileOrDirectory {
            return []
        } catch {
            throw failure(path, error)
        }
    }

    /// Gives a file another name, in place of any file that has it.
    ///
    /// - Parameters:
    ///   - path: The file.
    ///   - newPath: Its new name. The folders on the way are made.
    /// - Throws: ``WriteError/disk(path:reason:)`` if it can't be moved, or a symbolic link is in the way.
    public func move(_ path: WritablePath, to newPath: WritablePath) throws(WriteError) {
        try checkFolder(path.components.dropLast(), of: path)
        try makeFolder(of: newPath)
        try remove(newPath)
        do {
            try FileManager.default.moveItem(
                at: folder.location(of: path.components), to: folder.location(of: newPath.components))
        } catch {
            throw failure(newPath, error)
        }
    }

    /// Removes a file, if it is there.
    ///
    /// - Parameter path: The file.
    /// - Throws: ``WriteError/disk(path:reason:)`` if it can't be removed, or a symbolic link is in the way.
    public func remove(_ path: WritablePath) throws(WriteError) {
        do {
            try FileDescriptor.open(filePath(path.components.dropLast()), .readOnly, options: .noLinks).close()
            try FileManager.default.removeItem(at: folder.location(of: path.components))
        } catch Errno.noSuchFileOrDirectory, CocoaError.fileNoSuchFile {
            return
        } catch {
            throw failure(path, error)
        }
    }

    // MARK: Steps

    /// Writes to a file whose folder exists.
    ///
    /// - Parameters:
    ///   - bytes: What to write.
    ///   - path: The file.
    ///   - options: Whether to replace or to add.
    /// - Throws: ``WriteError/disk(path:reason:)`` if it can't be written.
    private func write(
        _ bytes: some Sequence<UInt8>, to path: WritablePath, options: FileDescriptor.OpenOptions
    ) throws(WriteError) {
        do {
            let file = try FileDescriptor.open(
                filePath(path.components), .writeOnly, options: [.create, .noLinks, options],
                permissions: [.ownerReadWrite, .groupRead, .otherRead])
            try file.closeAfter { _ = try file.writeAll(bytes) }
        } catch {
            throw failure(path, error)
        }
    }

    /// Makes the folders on the way to a file (`FS_CreatePath`).
    ///
    /// - Parameter path: The file.
    /// - Throws: ``WriteError/disk(path:reason:)`` if one can't be made, or a symbolic link is in the way.
    private func makeFolder(of path: WritablePath) throws(WriteError) {
        for count in 1..<path.components.count {
            let names = path.components.prefix(count)
            do {
                try FileManager.default.createDirectory(
                    at: folder.location(of: names), withIntermediateDirectories: false)
            } catch CocoaError.fileWriteFileExists {
                // It may be a link, which the check below finds.
            } catch {
                throw failure(path, error)
            }
            try checkFolder(names, of: path)
        }
    }

    /// Checks that a folder exists and that no symbolic link leads to it.
    ///
    /// - Parameters:
    ///   - names: The names on the way to the folder.
    ///   - path: The file that is written, for the error.
    /// - Throws: ``WriteError/disk(path:reason:)`` if it isn't so.
    private func checkFolder(_ names: ArraySlice<String>, of path: WritablePath) throws(WriteError) {
        do {
            try FileDescriptor.open(filePath(names), .readOnly, options: [.directory, .noLinks]).close()
        } catch {
            throw failure(path, error)
        }
    }

    /// Returns the whole path of something in the folder.
    ///
    /// - Parameter names: The names on the way to it.
    /// - Returns: The path.
    private func filePath(_ names: some Sequence<String>) -> FilePath {
        FilePath(folder.location(of: names).path(percentEncoded: false))
    }

    /// Returns the error for something that the disk refused.
    ///
    /// - Parameters:
    ///   - path: The file.
    ///   - error: What the system says.
    /// - Returns: The error.
    private func failure(_ path: WritablePath, _ error: any Error) -> WriteError {
        .disk(path: path.text, reason: (error as? Errno)?.description ?? error.localizedDescription)
    }

    /// Returns the names on the way to a place, with every symbolic link replaced by what it leads to.
    ///
    /// - Parameter url: The place, which doesn't have to exist.
    /// - Returns: The names from the root of the disk.
    private static func canonicalComponents(of url: URL) -> [String] {
        let resolved = url.standardizedFileURL.resolvingSymlinksInPath()
        if let path = try? resolved.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath {
            return path.split(separator: "/").map(String.init)
        }
        let parent = resolved.deletingLastPathComponent()
        guard parent != resolved, resolved.path() != "/" else { return [] }
        return canonicalComponents(of: parent) + [resolved.lastPathComponent]
    }
}

extension FileDescriptor.OpenOptions {
    /// Refuses a path with a symbolic link anywhere in it (`O_NOFOLLOW_ANY`).
    fileprivate static let noLinks = FileDescriptor.OpenOptions(rawValue: O_NOFOLLOW_ANY)
}
