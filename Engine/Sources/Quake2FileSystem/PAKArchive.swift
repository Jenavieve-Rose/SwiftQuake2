// SPDX-License-Identifier: GPL-2.0-or-later
// FS_LoadPackFile of id's qcommon/files.c, and dpackheader_t and dpackfile_t of qcommon/qfiles.h.
public import Foundation
public import Quake2Foundation

/// An archive of game files (`pack_t`): `pak0.pak` and its like.
///
/// The files lie in it uncompressed, and a directory gives the name, place and length of each. Nothing in the
/// directory is trusted (bug B-2.1). The archive stays on the disk, and only the parts that are asked for are read.
///
/// ```swift
/// let archive = try PAKArchive(Data(contentsOf: file, options: .mappedIfSafe), name: "baseq2/pak0.pak")
/// let configuration = archive.contents(of: "default.cfg")
/// ```
public struct PAKArchive: Sendable {
    /// A file in the archive (`packfile_t`).
    struct Entry: Sendable {
        /// The name as it is written in the directory.
        let name: String

        /// The place of the contents, in bytes from the start of the archive.
        let range: Range<Int>
    }

    /// The largest number of files that an archive may have (`MAX_FILES_IN_PACK`).
    public static let maximumFileCount = 4096

    /// The first four bytes of every archive (`IDPAKHEADER`).
    private static let magic = Array("PACK".utf8)

    /// The size of the header in bytes: the magic, then the place and the length of the directory.
    private static let headerSize = 12

    /// The size of the name in a directory entry, in bytes.
    private static let nameSize = 56

    /// The size of a directory entry in bytes: the name, then the place and the length of the contents.
    private static let entrySize = nameSize + 8

    /// The archive's name for messages, which is its path.
    public let label: String

    /// The number of files that the directory lists, with those that were left out.
    public let fileCount: Int

    /// What is wrong with the entries that were left out.
    public let faults: [MalformedDataError]

    /// The files, in the order of the directory.
    private let entries: [Entry]

    /// The position in ``entries`` of each file, by its name in small letters.
    private let positions: [String: Int]

    /// The whole archive.
    private let data: Data

    /// Opens an archive.
    ///
    /// An entry that points outside the archive is left out and noted in ``faults``.
    ///
    /// - Parameters:
    ///   - data: The whole archive, which can be mapped into memory.
    ///   - name: Its name, for messages.
    /// - Throws: `MalformedDataError` if this isn't an archive, or if its directory lies outside it or is too long.
    public init(_ data: Data, name: String) throws(MalformedDataError) {
        let directory = try Self.directory(of: data, name: name)
        var reader = BinaryReader([UInt8](data[directory.offset(by: data.startIndex)]), file: name)
        var entries: [Entry] = []
        var positions: [String: Int] = [:]
        var faults: [MalformedDataError] = []
        for index in 0..<directory.count / Self.entrySize {
            let name = try reader.readString(length: Self.nameSize)
            let offset = Int(try reader.readInteger(as: Int32.self))
            let count = Int(try reader.readInteger(as: Int32.self))
            guard offset >= 0, count >= 0, offset + count <= data.count else {
                faults.append(
                    MalformedDataError(
                        file: reader.file, section: "directory", offset: directory.lowerBound + index * Self.entrySize,
                        reason: .invalid("\(name) is left out: \(count) bytes at \(offset) don't lie in the archive")))
                continue
            }
            // The first of two files with one name is the one that id's search finds.
            positions[name.lowercasedASCII] = positions[name.lowercasedASCII] ?? entries.count
            entries.append(Entry(name: name, range: offset..<offset + count))
        }
        self.data = data
        self.entries = entries
        self.positions = positions
        self.faults = faults
        label = name
        fileCount = directory.count / Self.entrySize
    }

    /// The names of the files as the directory gives them, in its order.
    ///
    /// - Complexity: O(*n*), where *n* is the number of files.
    public var names: [String] {
        entries.map(\.name)
    }

    /// Returns the contents of a file.
    ///
    /// - Parameter name: The file's whole name, in any case.
    /// - Returns: The contents, or `nil` if there is no such file.
    public func contents(of name: String) -> [UInt8]? {
        entry(named: name).map { contents(of: $0) }
    }

    /// Returns a file.
    ///
    /// - Parameter name: The file's whole name, in any case.
    /// - Returns: The file, or `nil` if the archive doesn't have it.
    func entry(named name: String) -> Entry? {
        positions[name.lowercasedASCII].map { entries[$0] }
    }

    /// Reads the contents of a file from the disk.
    ///
    /// - Parameter entry: A file of this archive.
    /// - Returns: The contents.
    func contents(of entry: Entry) -> [UInt8] {
        [UInt8](data[entry.range.offset(by: data.startIndex)])
    }

    /// Returns the place of an archive's directory.
    ///
    /// - Parameters:
    ///   - data: The archive.
    ///   - name: Its name, for errors.
    /// - Returns: The place in bytes from the start of the archive.
    /// - Throws: `MalformedDataError` if there is no directory that can be read.
    private static func directory(of data: Data, name: String) throws(MalformedDataError) -> Range<Int> {
        var header = BinaryReader([UInt8](data.prefix(headerSize)), file: name, section: "header")
        guard try header.readBytes(magic.count).elementsEqual(magic) else {
            throw MalformedDataError(
                file: name, section: "header", offset: 0, reason: .invalid("it is not a packfile"))
        }
        let offset = Int(try header.readInteger(as: Int32.self))
        let length = Int(try header.readInteger(as: Int32.self))
        guard offset >= 0, length >= 0, offset + length <= data.count else {
            let reason = "\(length) bytes at \(offset) don't lie within the \(data.count) there are"
            throw MalformedDataError(file: name, section: "directory", offset: magic.count, reason: .invalid(reason))
        }
        guard length / entrySize <= maximumFileCount else {
            let reason = "it has \(length / entrySize) files, and \(maximumFileCount) are allowed"
            throw MalformedDataError(file: name, section: "directory", offset: offset, reason: .invalid(reason))
        }
        return offset..<offset + length
    }
}

extension Range<Int> {
    /// Returns the range moved up.
    ///
    /// - Parameter distance: How far.
    /// - Returns: The moved range.
    fileprivate func offset(by distance: Int) -> Range<Int> {
        lowerBound + distance..<upperBound + distance
    }
}
