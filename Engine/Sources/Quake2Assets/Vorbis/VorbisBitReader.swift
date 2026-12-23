// SPDX-License-Identifier: GPL-2.0-or-later
// Section 2 of the Vorbis I specification of Xiph.Org.
import Quake2Foundation

/// Reads the numbers of a Vorbis packet, which take any number of bits.
///
/// The first bit is the lowest of its byte.
///
/// ```swift
/// var bits = VorbisBitReader(packet)
/// let isLong = bits.read(1) == 1
/// ```
struct VorbisBitReader {
    /// The bytes of the packet, and perhaps others around them.
    private let bytes: [UInt8]

    /// The position of the next byte.
    private var position: Int

    /// The position after the packet's last byte.
    private let end: Int

    /// The bits that were taken from the bytes and not read yet, the next one lowest.
    private var buffer: UInt64 = 0

    /// The number of bits in the buffer.
    private var bufferedCount = 0

    /// Creates a reader at the start of a packet.
    ///
    /// - Parameters:
    ///   - bytes: The bytes that hold the packet.
    ///   - range: Where the packet lies.
    init(_ bytes: [UInt8], range: Range<Int>) {
        self.bytes = bytes
        position = range.lowerBound
        end = range.upperBound
    }

    /// The number of bits that are left.
    var remainingCount: Int {
        (end - position) * 8 + bufferedCount
    }

    /// Fills the buffer to at least 32 bits, or with all that is left.
    private mutating func fill() {
        while bufferedCount <= 56, position < end {
            buffer |= UInt64(bytes[position]) << UInt64(bufferedCount)
            bufferedCount += 8
            position += 1
        }
    }

    /// Returns the next bits without moving past them.
    ///
    /// - Parameter count: The number of bits, up to 32.
    /// - Returns: The bits. Those after the packet's end are zero.
    mutating func peek(_ count: Int) -> Int {
        if bufferedCount < count { fill() }
        return Int(truncatingIfNeeded: buffer & (1 << UInt64(count) - 1))
    }

    /// Moves past some bits.
    ///
    /// - Parameter count: The number of bits, which were looked at before.
    /// - Returns: `false` if the packet has fewer bits. Nothing is left then.
    mutating func skip(_ count: Int) -> Bool {
        guard count <= bufferedCount else {
            (buffer, bufferedCount, position) = (0, 0, end)
            return false
        }
        buffer >>= UInt64(count)
        bufferedCount -= count
        return true
    }

    /// Reads a number.
    ///
    /// - Parameter count: The number of bits, up to 32.
    /// - Returns: The number, or `nil` if the packet ends first. That is no error in a packet of sound: the rest of it
    ///   is silent.
    mutating func read(_ count: Int) -> Int? {
        let value = peek(count)
        return skip(count) ? value : nil
    }
}

/// Reads the numbers of a Vorbis header, in which a missing bit is an error.
///
/// ```swift
/// let count = try reader.read(6) + 1
/// ```
struct VorbisHeaderReader {
    /// The bits.
    private var bits: VorbisBitReader

    /// A reader for the whole file, which makes the errors.
    private let file: BinaryReader

    /// The numbers of the codebooks' vectors that may still be made, so that a small file can't fill the memory.
    private var vectorBudget = 1 << 22

    /// Creates a reader.
    ///
    /// - Parameters:
    ///   - bits: The bits of the packet.
    ///   - file: A reader for the file, for errors.
    init(_ bits: VorbisBitReader, file: BinaryReader) {
        self.bits = bits
        self.file = file
    }

    /// The number of bits that are left.
    var remainingCount: Int {
        bits.remainingCount
    }

    /// Reads a number.
    ///
    /// - Parameter count: The number of bits, up to 32.
    /// - Returns: The number.
    /// - Throws: `MalformedDataError` if the header ends first.
    mutating func read(_ count: Int) throws(MalformedDataError) -> Int {
        guard let value = bits.read(count) else { throw malformed("a header ends too early") }
        return value
    }

    /// Reads a Boolean value.
    ///
    /// - Returns: Whether the next bit is set.
    /// - Throws: `MalformedDataError` if the header ends first.
    mutating func readFlag() throws(MalformedDataError) -> Bool {
        try read(1) == 1
    }

    /// Reads the position of something in a list.
    ///
    /// - Parameters:
    ///   - count: The number of bits.
    ///   - limit: The length of the list.
    ///   - name: What the list holds, for errors.
    /// - Returns: The position.
    /// - Throws: `MalformedDataError` if there is nothing at the position.
    mutating func readIndex(
        _ count: Int, below limit: Int, of name: String
    ) throws(MalformedDataError) -> Int {
        let index = try read(count)
        guard index < limit else { throw malformed("there is no \(name) \(index)") }
        return index
    }

    /// Takes the room for some numbers of a codebook's vectors.
    ///
    /// - Parameter count: How many.
    /// - Throws: `MalformedDataError` if all codebooks together have too many.
    mutating func reserveVectors(_ count: Int) throws(MalformedDataError) {
        guard count <= vectorBudget else { throw malformed("the codebooks are too large") }
        vectorBudget -= count
    }

    /// Returns an error.
    ///
    /// - Parameter reason: What is wrong.
    /// - Returns: The error.
    func malformed(_ reason: String) -> MalformedDataError {
        file.malformed(reason)
    }
}
