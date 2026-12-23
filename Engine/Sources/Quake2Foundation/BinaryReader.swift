// SPDX-License-Identifier: GPL-2.0-or-later

/// Reads the little-endian values of a file format, one after the other.
///
/// Nothing it reads is trusted: a count or an offset that points outside the data throws a ``MalformedDataError``.
/// A reader for one part of a file shares the file's bytes, and reports places in the whole file.
///
/// ```swift
/// var header = BinaryReader(bytes, file: "maps/base1.bsp", section: "header")
/// let version = try header.readInteger(as: Int32.self)
/// ```
public struct BinaryReader: Sendable {
    /// The bytes of the whole file.
    private let bytes: [UInt8]

    /// The part of the file that this reader may read.
    private let range: Range<Int>

    /// The position of the next value in the whole file.
    private var position: Int

    /// The name of the file, for errors.
    public let file: String

    /// The name of the part of the file, for errors.
    public let section: String

    /// Creates a reader at the start of some bytes.
    ///
    /// - Parameters:
    ///   - bytes: The whole file or message.
    ///   - file: Its name, for errors.
    ///   - section: The name of the part that is read first, for errors.
    public init(_ bytes: [UInt8], file: String, section: String = "data") {
        self.init(bytes, range: bytes.indices, file: file, section: section)
    }

    /// Creates a reader for a part of a file.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - range: The part, which must lie within the file.
    ///   - file: The file's name.
    ///   - section: The part's name.
    private init(_ bytes: [UInt8], range: Range<Int>, file: String, section: String) {
        self.bytes = bytes
        self.range = range
        self.file = file
        self.section = section
        position = range.lowerBound
    }

    /// The number of bytes between the next value and the end of the reader's part.
    public var remainingCount: Int {
        range.upperBound - position
    }

    /// Moves to another place in the reader's part.
    ///
    /// - Parameter offset: The place, in bytes from the start of the part. The end is allowed.
    /// - Throws: ``MalformedDataError`` if the place lies outside the part.
    public mutating func seek(to offset: Int) throws(MalformedDataError) {
        guard (0...range.count).contains(offset) else { throw malformed("the offset \(offset) lies outside it") }
        position = range.lowerBound + offset
    }

    /// Returns a reader for a part of this reader's data.
    ///
    /// - Parameters:
    ///   - offset: Where the part starts, in bytes from the start of this reader's data.
    ///   - count: The part's length in bytes.
    ///   - section: The part's name, for errors.
    /// - Returns: A reader at the start of the part.
    /// - Throws: ``MalformedDataError`` if the part doesn't lie within this reader's data.
    public func subreader(
        at offset: Int, count: Int, section: String
    ) throws(MalformedDataError) -> BinaryReader {
        guard offset >= 0, count >= 0, offset <= range.count, count <= range.count - offset else {
            let reason = "\(count) bytes at \(offset) don't lie within the \(range.count) there are"
            throw MalformedDataError(
                file: file, section: section, offset: range.lowerBound, reason: .invalid(reason))
        }
        let start = range.lowerBound + offset
        return BinaryReader(bytes, range: start..<start + count, file: file, section: section)
    }

    /// Reads some bytes.
    ///
    /// - Parameter count: How many.
    /// - Returns: The bytes, which share the file's storage.
    /// - Throws: ``MalformedDataError`` if fewer are left. The reader then stays where it was.
    public mutating func readBytes(_ count: Int) throws(MalformedDataError) -> ArraySlice<UInt8> {
        guard count >= 0, count <= remainingCount else {
            let reason = MalformedDataError.Reason.truncated(needed: count, available: remainingCount)
            throw MalformedDataError(file: file, section: section, offset: position, reason: reason)
        }
        defer { position += count }
        return bytes[position..<position + count]
    }

    /// Reads an integer of up to 64 bits.
    ///
    /// - Parameter type: The integer's type, such as `Int16.self`.
    /// - Returns: The integer.
    /// - Throws: ``MalformedDataError`` if the data ends first.
    public mutating func readInteger<Value: FixedWidthInteger>(
        as type: Value.Type
    ) throws(MalformedDataError) -> Value {
        let size = Value.bitWidth / 8
        guard size <= remainingCount else {
            let reason = MalformedDataError.Reason.truncated(needed: size, available: remainingCount)
            throw MalformedDataError(file: file, section: section, offset: position, reason: reason)
        }
        // A plain loop, since a map has half a million integers and a debug build has to read them too.
        var bits: UInt64 = 0
        var index = position + size
        while index > position {
            index -= 1
            bits = bits << 8 | UInt64(bytes[index])
        }
        position += size
        return Value(truncatingIfNeeded: bits)
    }

    /// Reads a single-precision number.
    ///
    /// - Returns: The number, which can be infinite or not a number.
    /// - Throws: ``MalformedDataError`` if the data ends first.
    public mutating func readFloat() throws(MalformedDataError) -> Float {
        Float(bitPattern: try readInteger(as: UInt32.self))
    }

    /// Reads three single-precision numbers, which id's formats use for points and directions.
    ///
    /// - Returns: The vector.
    /// - Throws: ``MalformedDataError`` if the data ends first.
    public mutating func readVector() throws(MalformedDataError) -> SIMD3<Float> {
        let first = try readFloat()
        let second = try readFloat()
        return SIMD3(first, second, try readFloat())
    }

    /// Reads a text from a field of a fixed size.
    ///
    /// - Parameter length: The size of the field in bytes.
    /// - Returns: The text up to the first zero, or the whole field if it has none.
    /// - Throws: ``MalformedDataError`` if the data ends first.
    public mutating func readString(length: Int) throws(MalformedDataError) -> String {
        String(latin1Until0: try readBytes(length))
    }

    /// Returns an error for a value that isn't allowed, with the reader's current place.
    ///
    /// - Parameter reason: What is wrong with the value.
    /// - Returns: The error, for the caller to throw.
    public func malformed(_ reason: String) -> MalformedDataError {
        MalformedDataError(file: file, section: section, offset: position, reason: .invalid(reason))
    }
}
