// SPDX-License-Identifier: GPL-2.0-or-later
import CryptoKit
import Foundation

/// The player's own copy of the game's data, checked and ready for tests to read.
///
/// The repository holds no game data, so tests that need it look for a folder on this Mac: the one named by
/// the environment variable `SWIFTQUAKE2_DATA`, or else a `Game2` folder in any folder above the project.
/// ``installed`` finds it once for each test run and checks every archive's SHA-256. Tests mount only
/// ``archives``: the folder may also hold loose files and other people's archives, which would change the
/// expected numbers.
///
/// ```swift
/// @Test(.tags(.retailData), .enabled(if: RetailData.isAvailable))
/// func opensTheFirstArchive() throws {
///     let archive = try RetailData.installed.get().url(of: "baseq2/pak0.pak")
/// }
/// ```
public struct RetailData: Sendable {
    /// The folder that holds `baseq2`, `xatrix` and `rogue`.
    public let folder: URL

    /// The archives in the folder that were checked, in mounting order.
    public let archives: [RetailArchive]

    /// The data found on this Mac, or the reason why there is none to use.
    ///
    /// It is worked out on first use, which reads every archive once.
    public static let installed: Result<RetailData, RetailDataError> = Result { () throws(RetailDataError) in
        let project = URL(filePath: #filePath, directoryHint: .notDirectory)
        guard let folder = locate(environment: ProcessInfo.processInfo.environment, above: project) else {
            throw .folderNotFound
        }
        return try open(at: folder)
    }

    /// A Boolean value that indicates whether tests can use retail data on this Mac.
    ///
    /// Give it to `.enabled(if:)`, so that a test without data is reported as skipped and never as passed.
    public static var isAvailable: Bool {
        if case .success = installed { true } else { false }
    }

    /// Returns the location of an archive or a loose file below the data folder.
    ///
    /// - Parameter path: A path below ``folder``, such as `baseq2/pak0.pak`.
    /// - Returns: The file's location, whether or not the file exists.
    public func url(of path: String) -> URL {
        folder.appending(path: path, directoryHint: .notDirectory)
    }

    /// Finds the data folder without opening anything in it.
    ///
    /// The environment variable wins even when its folder doesn't exist, so that a mistyped path is reported
    /// and not silently replaced by another folder.
    ///
    /// - Parameters:
    ///   - environment: The process's environment variables.
    ///   - start: A file or folder inside the project; the search goes up from there to the root.
    /// - Returns: The folder, or `nil` if the variable isn't set and no folder above holds `Game2/baseq2`.
    public static func locate(environment: [String: String], above start: URL) -> URL? {
        if let path = environment["SWIFTQUAKE2_DATA"], !path.isEmpty {
            return URL(filePath: path, directoryHint: .isDirectory)
        }
        var parent = start.standardizedFileURL
        while parent.path() != "/" {
            parent.deleteLastPathComponent()
            let candidate = parent.appending(path: "Game2", directoryHint: .isDirectory)
            if isDirectory(candidate.appending(path: "baseq2", directoryHint: .isDirectory)) {
                return candidate
            }
        }
        return nil
    }

    /// Opens a data folder after checking every expected archive in it.
    ///
    /// - Parameters:
    ///   - folder: The folder that holds `baseq2`, `xatrix` and `rogue`.
    ///   - archives: The archives that must be there, byte for byte.
    /// - Returns: The checked data.
    /// - Throws: ``RetailDataError/folderNotFound`` if the folder doesn't exist,
    ///   ``RetailDataError/archiveMissing(_:)`` or ``RetailDataError/archiveChanged(_:)`` for the first
    ///   archive that isn't as expected.
    public static func open(
        at folder: URL, expecting archives: [RetailArchive] = RetailArchive.identified
    ) throws(RetailDataError) -> RetailData {
        guard isDirectory(folder) else { throw .folderNotFound }
        let data = RetailData(folder: folder, archives: archives)
        for archive in archives {
            let file = data.url(of: archive.path)
            guard let handle = try? FileHandle(forReadingFrom: file) else { throw .archiveMissing(archive.path) }
            defer { try? handle.close() }
            guard let size = try? handle.seekToEnd(), size == archive.byteCount,
                (try? handle.seek(toOffset: 0)) != nil, digest(of: handle) == archive.sha256
            else { throw .archiveChanged(archive.path) }
        }
        return data
    }

    /// Returns `true` if a folder exists at a location; otherwise, `false`.
    ///
    /// - Parameter location: The location to look at. Symbolic links are followed.
    /// - Returns: Whether a folder is there.
    private static func isDirectory(_ location: URL) -> Bool {
        let resolved = location.resolvingSymlinksInPath()
        return (try? resolved.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    /// Returns the SHA-256 of the rest of a file, read four megabytes at a time.
    ///
    /// - Parameter handle: An open file, positioned at the first byte to include.
    /// - Returns: The digest as 64 lower-case hexadecimal digits, or `nil` if the file can't be read.
    private static func digest(of handle: FileHandle) -> String? {
        var hash = SHA256()
        do {
            while let chunk = try handle.read(upToCount: 4 << 20), !chunk.isEmpty {
                hash.update(data: chunk)
            }
        } catch {
            return nil
        }
        return hash.finalize().map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
    }
}
