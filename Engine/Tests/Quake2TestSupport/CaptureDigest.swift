// SPDX-License-Identifier: GPL-2.0-or-later
// The seeded numbers and the digest that the reference's seeded_digest.c shares between its programs.
import CryptoKit

/// The digest of everything that a row of a capture stands for, in the order in which the reference adds it.
///
/// ```swift
/// var digest = CaptureDigest()
/// digest.add(1.5)
/// digest.text  // 64 hexadecimal digits
/// ```
public struct CaptureDigest {
    /// The bytes that wait to be hashed.
    private var pending: [UInt8] = []

    /// The hash of the bytes before them.
    private var hash = SHA256()

    /// Creates a digest of nothing.
    public init() {
        pending.reserveCapacity(Self.blockSize)
    }

    /// How many bytes are gathered before they are hashed.
    private static let blockSize = 1 << 16

    /// Adds a number as a 32-bit integer, lowest byte first.
    ///
    /// - Parameter number: The number.
    public mutating func add(_ number: Int32) {
        let bits = UInt32(bitPattern: number)
        pending.append(UInt8(truncatingIfNeeded: bits))
        pending.append(UInt8(truncatingIfNeeded: bits >> 8))
        pending.append(UInt8(truncatingIfNeeded: bits >> 16))
        pending.append(UInt8(truncatingIfNeeded: bits >> 24))
        if pending.count >= Self.blockSize { flush() }
    }

    /// Adds a number as a 32-bit integer.
    ///
    /// - Parameter number: The number, which fits.
    public mutating func add(_ number: Int) {
        add(Int32(truncatingIfNeeded: number))
    }

    /// Adds a truth value as the integer 1 or 0.
    ///
    /// - Parameter value: The value.
    public mutating func add(_ value: Bool) {
        add(value ? 1 : 0)
    }

    /// Adds the bits of a number.
    ///
    /// - Parameter number: The number.
    public mutating func add(_ number: Float) {
        add(Int32(bitPattern: number.bitPattern))
    }

    /// Adds the bits of a vector's components.
    ///
    /// - Parameter vector: The vector.
    public mutating func add(_ vector: SIMD3<Float>) {
        add(vector.x)
        add(vector.y)
        add(vector.z)
    }

    /// Adds bytes.
    ///
    /// - Parameter bytes: The bytes.
    public mutating func add(_ bytes: [UInt8]) {
        pending += bytes
    }

    /// The digest as 64 lower-case hexadecimal digits.
    public var text: String {
        var complete = self
        complete.flush()
        return complete.hash.finalize().hexadecimal
    }

    /// Hashes the bytes that wait.
    private mutating func flush() {
        hash.update(data: pending)
        pending.removeAll(keepingCapacity: true)
    }
}

extension Sequence<UInt8> {
    /// The bytes as lower-case hexadecimal digits, two for each.
    ///
    /// - Complexity: O(*n*), where *n* is the number of bytes.
    public var hexadecimal: String {
        map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
    }
}

/// The numbers of the reference's program, which come from the same generator.
extension SeededGenerator {
    /// Returns a whole number (`number_below`).
    ///
    /// - Parameter limit: How many numbers there are to choose from.
    /// - Returns: A number from 0 up to but not including the limit.
    public mutating func number(below limit: Int) -> Int {
        Int(next() % UInt64(limit))
    }

    /// Returns a number with a fraction (`number_between`).
    ///
    /// - Parameters:
    ///   - low: The smallest number.
    ///   - high: The number that is just out of reach.
    /// - Returns: A number between them.
    public mutating func number(from low: Float, to high: Float) -> Float {
        let part = Float(next() >> 40) / 16_777_216
        return low + (high - low) * part
    }

    /// Returns a vector whose components lie between two numbers (`vector_between`).
    ///
    /// - Parameters:
    ///   - low: The smallest number.
    ///   - high: The number that is just out of reach.
    /// - Returns: The vector.
    public mutating func vector(from low: Float, to high: Float) -> SIMD3<Float> {
        let x = number(from: low, to: high)
        let y = number(from: low, to: high)
        let z = number(from: low, to: high)
        return SIMD3(x, y, z)
    }
}
