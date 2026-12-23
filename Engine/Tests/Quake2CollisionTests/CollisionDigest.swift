// SPDX-License-Identifier: GPL-2.0-or-later
// The seeded numbers and the digest of the reference's program refcollision.
import CryptoKit
import Quake2Collision
import Quake2Foundation
import Quake2TestSupport

/// The digest of everything that a row of a capture stands for, in the order in which the reference adds it.
///
/// ```swift
/// var digest = CollisionDigest()
/// digest.add(trace)
/// digest.text  // 64 hexadecimal digits
/// ```
struct CollisionDigest {
    /// The bytes that wait to be hashed.
    private var pending: [UInt8] = []

    /// The hash of the bytes before them.
    private var hash = SHA256()

    /// Creates a digest of nothing.
    init() {
        pending.reserveCapacity(Self.blockSize)
    }

    /// How many bytes are gathered before they are hashed.
    private static let blockSize = 1 << 16

    /// Adds a number as a 32-bit integer, lowest byte first.
    ///
    /// - Parameter number: The number.
    mutating func add(_ number: Int32) {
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
    mutating func add(_ number: Int) {
        add(Int32(truncatingIfNeeded: number))
    }

    /// Adds a truth value as the integer 1 or 0.
    ///
    /// - Parameter value: The value.
    mutating func add(_ value: Bool) {
        add(value ? 1 : 0)
    }

    /// Adds the bits of a number.
    ///
    /// - Parameter number: The number.
    mutating func add(_ number: Float) {
        add(Int32(bitPattern: number.bitPattern))
    }

    /// Adds the bits of a vector's components.
    ///
    /// - Parameter vector: The vector.
    mutating func add(_ vector: SIMD3<Float>) {
        add(vector.x)
        add(vector.y)
        add(vector.z)
    }

    /// Adds bytes.
    ///
    /// - Parameter bytes: The bytes.
    mutating func add(_ bytes: [UInt8]) {
        pending += bytes
    }

    /// Adds what a trace gave.
    ///
    /// - Parameters:
    ///   - trace: The result.
    ///   - names: The names of the map's surfaces, by their texture.
    mutating func add(_ trace: TraceResult, names: [[UInt8]]) {
        add(trace.isAllSolid)
        add(trace.startsSolid)
        add(trace.fraction)
        add(trace.end)
        add(trace.normal)
        if let texture = trace.surface.texture { add(names[texture]) }
        add(trace.surface.flags.rawValue)
        add(trace.surface.value)
        add(trace.contents.rawValue)
    }

    /// The digest as 64 lower-case hexadecimal digits.
    var text: String {
        var complete = self
        complete.flush()
        return complete.hash.finalize().map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
    }

    /// Hashes the bytes that wait.
    private mutating func flush() {
        hash.update(data: pending)
        pending.removeAll(keepingCapacity: true)
    }
}

/// The numbers of the reference's program, which come from the same generator.
extension SeededGenerator {
    /// Returns a whole number (`number_below`).
    ///
    /// - Parameter limit: How many numbers there are to choose from.
    /// - Returns: A number from 0 up to but not including the limit.
    mutating func number(below limit: Int) -> Int {
        Int(next() % UInt64(limit))
    }

    /// Returns a number with a fraction (`number_between`).
    ///
    /// - Parameters:
    ///   - low: The smallest number.
    ///   - high: The number that is just out of reach.
    /// - Returns: A number between them.
    mutating func number(from low: Float, to high: Float) -> Float {
        let part = Float(next() >> 40) / 16_777_216
        return low + (high - low) * part
    }

    /// Returns a vector whose components lie between two numbers (`vector_between`).
    ///
    /// - Parameters:
    ///   - low: The smallest number.
    ///   - high: The number that is just out of reach.
    /// - Returns: The vector.
    mutating func vector(from low: Float, to high: Float) -> SIMD3<Float> {
        let x = number(from: low, to: high)
        let y = number(from: low, to: high)
        let z = number(from: low, to: high)
        return SIMD3(x, y, z)
    }

    /// Returns a point in a box.
    ///
    /// - Parameter box: The box.
    /// - Returns: The point.
    mutating func point(in box: BoundingBox) -> SIMD3<Float> {
        let x = number(from: box.minimum.x, to: box.maximum.x)
        let y = number(from: box.minimum.y, to: box.maximum.y)
        let z = number(from: box.minimum.z, to: box.maximum.z)
        return SIMD3(x, y, z)
    }

    /// Returns a box to move (`random_box`).
    ///
    /// - Returns: A point, the box of something in the game, or one of any size.
    mutating func box() -> BoundingBox {
        switch number(below: 7) {
        case 0, 1: return .point
        case 2: return BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
        case 3: return BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 4))
        case 4: return BoundingBox(from: SIMD3(-32, -32, -24), to: SIMD3(32, 32, 32))
        case 5: return BoundingBox(from: .zero, to: SIMD3(16, 16, 16))
        default:
            let minimum = vector(from: -64, to: 0)
            return BoundingBox(from: minimum, to: vector(from: 0, to: 64))
        }
    }
}
