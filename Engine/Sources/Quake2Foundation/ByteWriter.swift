// SPDX-License-Identifier: GPL-2.0-or-later

/// Writes little-endian values one after the other, as ``BinaryReader`` reads them.
///
/// ```swift
/// var file = ByteWriter()
/// file.append(Int32(34))
/// file.append("base1", length: 64)
/// save(file.bytes)
/// ```
public struct ByteWriter: Sendable {
    /// What has been written so far.
    public private(set) var bytes: [UInt8] = []

    /// Creates an empty writer.
    public init() {}

    /// Writes an integer of any size.
    ///
    /// - Parameter value: The integer. Its type decides how many bytes it takes.
    public mutating func append(_ value: some FixedWidthInteger) {
        for shift in stride(from: 0, to: value.bitWidth, by: 8) {
            bytes.append(UInt8(truncatingIfNeeded: value >> shift))
        }
    }

    /// Writes a single-precision number.
    ///
    /// - Parameter value: The number.
    public mutating func append(_ value: Float) {
        append(value.bitPattern)
    }

    /// Writes the three components of a vector.
    ///
    /// - Parameter vector: The vector.
    public mutating func append(_ vector: SIMD3<Float>) {
        append(vector.x)
        append(vector.y)
        append(vector.z)
    }

    /// Writes bytes as they are.
    ///
    /// - Parameter newBytes: The bytes.
    public mutating func append(contentsOf newBytes: some Sequence<UInt8>) {
        bytes.append(contentsOf: newBytes)
    }

    /// Writes a text into a field of a fixed size, with zeros after it.
    ///
    /// - Parameters:
    ///   - text: The text. What doesn't fit in front of the last zero is left out.
    ///   - length: The size of the field in bytes, at least 1.
    public mutating func append(_ text: String, length: Int) {
        let field = text.latin1Bytes.prefix(length - 1)
        bytes.append(contentsOf: field)
        bytes.append(contentsOf: repeatElement(0, count: length - field.count))
    }
}
