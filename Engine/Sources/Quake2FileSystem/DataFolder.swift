// SPDX-License-Identifier: GPL-2.0-or-later
public import Foundation

/// A folder that holds the folders of games, and that no name of a game file leads out of.
///
/// The names come from maps, servers and commands, so every one is resolved here before the disk is touched (bug
/// B-2.4). Symbolic links in the folder are followed: they are the player's own.
///
/// ```swift
/// let data = DataFolder(URL(filePath: "/Games/Quake2"))
/// data.location(of: "maps/base1.bsp", in: ["baseq2"])   // /Games/Quake2/baseq2/maps/base1.bsp
/// data.location(of: "../../etc/hosts", in: ["baseq2"])  // nil
/// ```
public struct DataFolder: Sendable, Hashable {
    /// The folder's place.
    public let url: URL

    /// The folder's name in messages.
    public let label: String

    /// Creates a data folder.
    ///
    /// - Parameters:
    ///   - url: The folder's place.
    ///   - label: Its name in messages, or `nil` for its path.
    public init(_ url: URL, label: String? = nil) {
        self.url = url
        let path = url.path(percentEncoded: false)
        self.label = label ?? (path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path)
    }

    /// The names on the way from the root of the disk to the folder.
    ///
    /// - Complexity: O(*n*), where *n* is the length of the path.
    var components: [String] {
        url.path(percentEncoded: false).split(separator: "/").map(String.init)
    }

    /// Returns the place that a name of a game file stands for.
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - folder: The names of the folders to start from, below this one.
    /// - Returns: The place, whether or not there is anything, or `nil` if it lies outside this folder.
    func location(of name: String, in folder: [String] = []) -> URL? {
        Self.resolve(name, from: folder).map { location(of: $0) }
    }

    /// Returns the place of something below the folder.
    ///
    /// - Parameter components: The names on the way to it, all of them resolved.
    /// - Returns: The place.
    func location(of components: some Sequence<String>) -> URL {
        components.reduce(url) { $0.appending(component: $1) }
    }

    /// Returns the names on the way that a path describes.
    ///
    /// Both kinds of slash separate names, as on Windows. A `..` takes away the name before it.
    ///
    /// - Parameters:
    ///   - path: The path.
    ///   - start: The names on the way to where it starts.
    /// - Returns: The names, or `nil` if the path goes up past the first or can't be a path.
    static func resolve(_ path: String, from start: [String]) -> [String]? {
        guard !path.unicodeScalars.contains("\0") else { return nil }
        var names = start
        for name in path.split(whereSeparator: { $0 == "/" || $0 == "\\" }) where name != "." {
            if name != ".." {
                names.append(String(name))
            } else if names.popLast() == nil {
                return nil
            }
        }
        return names
    }
}

extension URL {
    /// The size of the file at this place in bytes, or `nil` if there is no file.
    ///
    /// A symbolic link counts as what it leads to. Folders and devices aren't files.
    ///
    /// - Complexity: It asks the disk each time.
    var regularFileSize: Int? {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey]
        guard let values = try? resolvingSymlinksInPath().resourceValues(forKeys: keys),
            values.isRegularFile == true
        else { return nil }
        return values.fileSize
    }
}
