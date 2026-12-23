// SPDX-License-Identifier: GPL-2.0-or-later

/// A builder of the little-endian bytes that id's files and messages are made of.
///
/// Tests use it to make small, exact inputs of their own, valid or damaged on purpose, instead of keeping
/// pieces of the retail data in the repository.
///
/// ```swift
/// var header = ByteBuilder()
/// header.append(text: "PACK")
/// header.append(Int32(12))
/// header.append(Int32(0))
/// #expect(header.bytes.count == 12)
/// ```
public struct ByteBuilder: Sendable, Hashable {
    /// The bytes built so far.
    public private(set) var bytes: [UInt8] = []

    /// Creates an empty builder.
    public init() {}

    /// Appends an integer, lowest byte first.
    ///
    /// - Parameter value: The integer; its type decides how many bytes are written.
    public mutating func append<Value: FixedWidthInteger>(_ value: Value) {
        var rest = UInt64(truncatingIfNeeded: value)
        var count = 0
        while count < Value.bitWidth {
            bytes.append(UInt8(truncatingIfNeeded: rest))
            rest >>= 8
            count += 8
        }
    }

    /// Appends a 32-bit floating-point number, lowest byte first.
    ///
    /// - Parameter value: The number; its exact bits are written, so a NaN keeps its payload.
    public mutating func append(_ value: Float) {
        append(value.bitPattern)
    }

    /// Appends 16-bit integers, one after the other.
    ///
    /// - Parameter values: The integers.
    public mutating func append(shorts values: [Int16]) {
        for value in values { append(value) }
    }

    /// Appends 32-bit integers, one after the other.
    ///
    /// - Parameter values: The integers.
    public mutating func append(integers values: [Int32]) {
        for value in values { append(value) }
    }

    /// Appends 32-bit floating-point numbers, one after the other.
    ///
    /// - Parameter values: The numbers.
    public mutating func append(floats values: [Float]) {
        for value in values { append(value) }
    }

    /// Appends raw bytes.
    ///
    /// - Parameter newBytes: The bytes, in order.
    public mutating func append(bytes newBytes: some Sequence<UInt8>) {
        bytes.append(contentsOf: newBytes)
    }

    /// Appends text as one byte for each character, with no terminator.
    ///
    /// - Parameter text: The text. Every character must be in U+0000 to U+00FF, as in id's files.
    public mutating func append(text: String) {
        for scalar in text.unicodeScalars {
            precondition(scalar.value <= 0xFF, "Game text has one byte for each character")
            bytes.append(UInt8(scalar.value))
        }
    }

    /// Appends text in a field of fixed size, filled up with zeros.
    ///
    /// Text that fills the field exactly has no terminating zero, which is one of the cases to test.
    ///
    /// ```swift
    /// directory.append(text: "maps/base1.bsp", paddedTo: 56)
    /// ```
    ///
    /// - Parameters:
    ///   - text: The text, no longer than the field.
    ///   - size: The field's size in bytes.
    public mutating func append(text: String, paddedTo size: Int) {
        let start = bytes.count
        append(text: text)
        let used = bytes.count - start
        precondition(used <= size, "The text is longer than its field")
        bytes.append(contentsOf: repeatElement(0, count: size - used))
    }

    /// Appends zeros until the length is a multiple of a number.
    ///
    /// - Parameter multiple: The alignment in bytes, greater than zero.
    public mutating func pad(toMultipleOf multiple: Int) {
        let excess = bytes.count % multiple
        if excess != 0 { bytes.append(contentsOf: repeatElement(0, count: multiple - excess)) }
    }

    /// Overwrites a 32-bit integer that was appended before its value was known.
    ///
    /// ```swift
    /// let directoryOffset = archive.bytes.count
    /// archive.replace(at: 4, with: Int32(directoryOffset))
    /// ```
    ///
    /// - Parameters:
    ///   - offset: The position of the integer's first byte.
    ///   - value: The value to write there, lowest byte first.
    public mutating func replace(at offset: Int, with value: Int32) {
        var replacement = ByteBuilder()
        replacement.append(value)
        bytes.replaceSubrange(offset..<offset + replacement.bytes.count, with: replacement.bytes)
    }
}
