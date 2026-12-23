// SPDX-License-Identifier: GPL-2.0-or-later
// FS_ListFiles and FS_NextPath of id's qcommon/files.c, and Sys_FindFirst of linux/q_shlinux.c.
import Foundation
import Quake2Foundation

/// The names in one folder of the search path that fit a pattern (`FS_ListFiles`).
///
/// ```swift
/// for listing in files.listings(matching: "players/*", kind: .folders) ?? [] { show(listing.names) }
/// ```
public struct FolderListing: Sendable {
    /// What to list, for id's `musthave` and `canthave`.
    public enum Kind: Sendable {
        /// Files and folders.
        case everything

        /// Folders only (`musthave` with `SFF_SUBDIR`).
        case folders

        /// Files only (`canthave` with `SFF_SUBDIR`).
        case files
    }

    /// The folder's path for messages.
    public let label: String

    /// The pattern without the folders in front of it.
    public let pattern: String

    /// The names without their folders, in the order of their bytes.
    ///
    /// id's code gives them in the order of the disk, which on Windows is that of the alphabet.
    public let names: [String]

    /// Lists a folder.
    ///
    /// A name that ends with a dot is left out, as in id's code. So is one that isn't of the kind; id's code for
    /// Windows left out everything after it too (bug B-2.11).
    ///
    /// - Parameters:
    ///   - url: The folder. One that doesn't exist has no names.
    ///   - label: Its path for messages.
    ///   - pattern: The pattern for the names. An empty one and `*.*` stand for all of them.
    ///   - kind: What to list.
    init(of url: URL, label: String, pattern: String, kind: Kind) {
        self.label = label
        self.pattern = pattern
        let filter = FilePattern(["", "*.*"].contains(pattern) ? "*" : pattern)
        let path = url.resolvingSymlinksInPath().path(percentEncoded: false)
        let all = (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []
        names =
            all.filter { name in
                guard filter.matches(name), name.utf8.last != UInt8(ascii: ".") else { return false }
                let item = url.appending(component: name).resolvingSymlinksInPath()
                guard let isFolder = try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory else {
                    return false
                }
                return kind == .everything || isFolder == (kind == .folders)
            }.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }
}

extension GameFileSystem {
    /// Lists the folders of the search path, but not the archives.
    ///
    /// Each folder comes once. id's `FS_NextPath` gave the first one twice (bug B-2.9).
    ///
    /// - Parameters:
    ///   - pattern: A pattern for names, which can have folders in front of it, such as `players/*`.
    ///   - kind: What to list.
    /// - Returns: A listing for each folder, the first searched first, or `nil` if the pattern leads out of them.
    public func listings(matching pattern: String, kind: FolderListing.Kind) -> [FolderListing]? {
        let (folder, namePattern) = pattern.replacing("\\", with: "/").splitAtLastSlash
        var listings: [FolderListing] = []
        for case .folder(let data, let game) in elements {
            guard let url = data.location(of: folder, in: [game.folderName]) else { return nil }
            let label = "\(data.label)/\(game.folderName)" + (folder.isEmpty ? "" : "/" + folder)
            listings.append(FolderListing(of: url, label: label, pattern: namePattern, kind: kind))
        }
        return listings
    }

    /// Returns the names of all files that fit a pattern, in archives and folders.
    ///
    /// - Parameter pattern: The pattern, whose folder has to be the file's own, such as `maps/*.bsp`.
    /// - Returns: The whole names, each once, in the order of the search path.
    public func names(matching pattern: String) -> [String] {
        let (folder, namePattern) = pattern.splitAtLastSlash
        let filter = FilePattern(namePattern)
        var seen: Set<String> = []
        return elements.flatMap { element in
            switch element {
            case .archive(let archive):
                archive.names.filter {
                    let parts = $0.splitAtLastSlash
                    return parts.folder.isEqualIgnoringASCIICase(to: folder) && filter.matches(parts.name)
                }
            case .folder(let data, let game):
                data.location(of: folder, in: [game.folderName]).map { url in
                    FolderListing(of: url, label: "", pattern: namePattern, kind: .files).names
                        .map { folder.isEmpty ? $0 : folder + "/" + $0 }
                } ?? []
            }
        }.filter { seen.insert($0.lowercased()).inserted }
    }
}

extension String {
    /// The path's folder, which can be empty, and the name in it.
    ///
    /// - Complexity: O(*n*), where *n* is the length of the path.
    fileprivate var splitAtLastSlash: (folder: String, name: String) {
        guard let slash = lastIndex(of: "/") else { return ("", self) }
        return (String(self[..<slash]), String(self[index(after: slash)...]))
    }
}
