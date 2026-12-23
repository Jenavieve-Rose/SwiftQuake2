// SPDX-License-Identifier: GPL-2.0-or-later

/// A builder of PAK archives, valid or damaged on purpose.
///
/// The files' contents come first and the directory after them, as in id's own archives. The properties change
/// single fields of the header or the directory, so a test can damage one thing at a time.
///
/// ```swift
/// var builder = PAKBuilder()
/// builder.add("maps/base1.bsp", "a map")
/// let archive = try PAKArchive(Data(builder.bytes), name: "pak0.pak")
/// ```
public struct PAKBuilder: Sendable {
    /// One entry of the directory.
    public struct Entry: Sendable {
        /// The bytes of the 56-byte name field, without the zeros that fill it up.
        public var name: String

        /// The position of the contents in bytes from the start of the archive.
        public var offset: Int32

        /// The length of the contents in bytes.
        public var count: Int32

        /// Creates an entry.
        ///
        /// - Parameters:
        ///   - name: The name.
        ///   - offset: The position of the contents.
        ///   - count: Their length in bytes.
        public init(name: String, offset: Int32, count: Int32) {
            self.name = name
            self.offset = offset
            self.count = count
        }
    }

    /// The entries, in the order of the directory.
    public var entries: [Entry] = []

    /// The first four bytes.
    public var magic = "PACK"

    /// The position of the directory that the header gives, or `nil` for the right one.
    public var directoryOffset: Int32?

    /// The length of the directory that the header gives, or `nil` for the right one.
    public var directoryLength: Int32?

    /// The contents of the files, one after the other.
    private var contents = ByteBuilder()

    /// The size of the header in bytes.
    private static let headerSize = 12

    /// Creates an archive without files.
    public init() {}

    /// Adds a file.
    ///
    /// - Parameters:
    ///   - name: Its name, at most 56 characters. A name of 56 has no zero after it.
    ///   - text: Its contents, one byte for each character.
    public mutating func add(_ name: String, _ text: String) {
        let offset = Int32(Self.headerSize + contents.bytes.count)
        contents.append(text: text)
        entries.append(Entry(name: name, offset: offset, count: Int32(text.unicodeScalars.count)))
    }

    /// The archive as it is on the disk.
    ///
    /// - Complexity: O(*n*), where *n* is the size of the archive.
    public var bytes: [UInt8] {
        var archive = ByteBuilder()
        archive.append(text: magic)
        archive.append(directoryOffset ?? Int32(Self.headerSize + contents.bytes.count))
        archive.append(directoryLength ?? Int32(entries.count * 64))
        archive.append(bytes: contents.bytes)
        for entry in entries {
            archive.append(text: entry.name, paddedTo: 56)
            archive.append(entry.offset)
            archive.append(entry.count)
        }
        return archive.bytes
    }
}
