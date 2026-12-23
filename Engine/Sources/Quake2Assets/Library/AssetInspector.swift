// SPDX-License-Identifier: GPL-2.0-or-later
public import Quake2FileSystem
public import Quake2Foundation

/// The work of `q2tool assets`: it counts, describes and copies the files of a game.
///
/// ```swift
/// let inspector = AssetInspector(files: files)
/// print(await inspector.census(execution: .parallel).text)
/// ```
public struct AssetInspector: Sendable {
    /// How many files of each kind a game has, and which of them are damaged.
    public struct Census: Sendable, Hashable {
        /// The files of one kind.
        public struct Row: Sendable, Hashable {
            /// The kind, or `nil` for files that the engine doesn't decode here, such as scripts and demos.
            public let kind: AssetKind?

            /// The number of files.
            public let fileCount: Int

            /// Their size in bytes.
            public let byteCount: Int
        }

        /// The kinds that there are, in the order of ``AssetKind``, with the other files last.
        public let rows: [Row]

        /// What is wrong with each file that can't be decoded.
        public let faults: [String]

        /// The census as a table with a line for each kind, and the faults after it.
        public var text: String {
            let lines = rows.map { "\($0.kind?.rawValue ?? "other")\t\($0.fileCount)\t\($0.byteCount)" }
            return (["kind\tfiles\tbytes"] + lines + faults).joined(separator: "\n")
        }
    }

    /// The library that finds and decodes the files.
    private let library: AssetLibrary

    /// Creates an inspector.
    ///
    /// - Parameter files: The files of the game.
    public init(files: GameFileSystem) {
        library = AssetLibrary(files: files)
    }

    /// The names of all files in the archives, and of the films and the music, without doubles and in order.
    public var fileNames: [String] {
        let files = library.files
        let media = files.cinematicNames.map { "video/\($0)" } + files.musicTracks.map(Self.musicName)
        return Set(files.archives.flatMap(\.names) + media).sorted()
    }

    /// Returns the name of a music track's file.
    ///
    /// - Parameter track: The track's number.
    /// - Returns: The name, whose number has two digits.
    private static func musicName(_ track: Int) -> String {
        "music/\(track < 10 ? "0" : "")\(track).ogg"
    }

    /// Decodes every file and counts them.
    ///
    /// - Parameter execution: Whether to decode them side by side, which gives the same result.
    /// - Returns: The census.
    public func census(execution: StageExecution) async -> Census {
        let library = library
        let names = fileNames
        let results = await execution.map(names) { name in
            library.load(name) { bytes throws(MalformedDataError) in
                _ = try AssetKind(fileName: name)?.summary(of: bytes, name: name)
                return bytes.count
            }
        }
        var totals: [AssetKind?: (files: Int, bytes: Int)] = [:]
        var faults: [String] = []
        for (name, result) in zip(names, results) {
            totals[AssetKind(fileName: name), default: (0, 0)].files += 1
            totals[AssetKind(fileName: name), default: (0, 0)].bytes += result.asset ?? 0
            if case .refused(let fault) = result { faults.append(fault) }
        }
        let rows = (AssetKind.allCases + [nil]).compactMap { kind in
            totals[kind].map { Census.Row(kind: kind, fileCount: $0.files, byteCount: $0.bytes) }
        }
        return Census(rows: rows, faults: faults)
    }

    /// Describes a file.
    ///
    /// - Parameter name: The file's name.
    /// - Returns: One line with its name, where it comes from, its size and what is in it, or what is wrong.
    public func description(of name: String) -> String {
        guard let file = library.files.file(named: name) else { return "\(name): there is no such file" }
        let result = library.load(name) { bytes throws(MalformedDataError) in
            try AssetKind(fileName: name)?.summary(of: bytes, name: name) ?? "not decoded"
        }
        switch result {
        case .loaded(let summary): return "\(name): \(file.byteCount) bytes in \(file.label), \(summary)"
        case .missing: return "\(name): there is no such file"
        case .refused(let fault): return fault
        }
    }

    /// Copies files out of the archives.
    ///
    /// - Parameters:
    ///   - prefix: How the names of the files start, such as `maps/` or the whole name of one.
    ///   - location: The folder to copy them to, which can't be that of the game.
    /// - Returns: The names of the files that were copied.
    /// - Throws: ``WriteError`` if a name isn't safe or the disk takes no more, and `EngineError` if a file can't be
    ///   read.
    public func extract(startingWith prefix: String, to location: WritableLocation) throws -> [String] {
        let names = fileNames.filter { $0.hasPrefix(prefix) }
        // All names are checked before the first file is written.
        let paths = try names.map { try WritablePath.extracted(named: $0, in: library.files.game) }
        for (name, path) in zip(names, paths) {
            guard let file = library.files.file(named: name) else { continue }
            try location.write(file.contents(), to: path)
        }
        return names
    }
}
