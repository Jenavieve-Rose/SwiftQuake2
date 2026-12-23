// SPDX-License-Identifier: GPL-2.0-or-later
// The MSG_Write and SZ_ functions of id's qcommon/common.c.
import Quake2Foundation

/// Writes the values of a message one after the other, as id's protocol packs them.
///
/// A message has room for a fixed number of bytes. When something doesn't fit, the message starts over with it and
/// remembers that in ``hasOverflowed``. id's code does the same for the buffers that may overflow, and stops the
/// whole game for the others. Here the owner of the message looks at ``hasOverflowed`` before sending it.
///
/// ```swift
/// var message = MessageWriter()
/// message.write(ServerMessage.Kind.print.rawValue)
/// message.write(PrintLevel.high.rawValue)
/// message.write("server quit\n")
/// ```
public struct MessageWriter: Sendable, Hashable {
    /// What has been written so far.
    public private(set) var bytes: [UInt8] = []

    /// How many bytes the message has room for.
    public let capacity: Int

    /// A Boolean value that indicates whether something didn't fit, so that what was written before is gone.
    ///
    /// Only ``removeAll()`` resets it.
    public private(set) var hasOverflowed = false

    /// Creates an empty message.
    ///
    /// - Parameter capacity: How many bytes there is room for. The default is the largest packet.
    public init(capacity: Int = MessageLimits.packetSize) {
        self.capacity = capacity
    }

    /// How many bytes there is still room for.
    public var remainingCapacity: Int {
        capacity - bytes.count
    }

    /// Empties the message, and forgets that anything didn't fit (`SZ_Clear`).
    public mutating func removeAll() {
        bytes.removeAll(keepingCapacity: true)
        hasOverflowed = false
    }

    /// Makes room for a value that has to stay in one piece (`SZ_GetSpace`).
    ///
    /// - Parameter count: The value's size in bytes.
    /// - Returns: `false` if the value is larger than the whole message, so that it must be left out.
    private mutating func makeRoom(for count: Int) -> Bool {
        if count > remainingCapacity {
            bytes.removeAll(keepingCapacity: true)
            hasOverflowed = true
        }
        return count <= capacity
    }

    /// Writes an integer, lowest byte first (`MSG_WriteByte`, `MSG_WriteShort`, `MSG_WriteLong`).
    ///
    /// - Parameter value: The integer. Its type decides how many bytes it takes.
    public mutating func write<Value: FixedWidthInteger>(_ value: Value) {
        guard makeRoom(for: Value.bitWidth / 8) else { return }
        var shift = 0
        while shift < Value.bitWidth {
            bytes.append(UInt8(truncatingIfNeeded: value >> shift))
            shift += 8
        }
    }

    /// Writes all bits of a number (`MSG_WriteFloat`).
    ///
    /// - Parameter value: The number.
    public mutating func write(_ value: Float) {
        write(value.bitPattern)
    }

    /// Writes bytes as they are (`SZ_Write`).
    ///
    /// - Parameter newBytes: The bytes, which stay in one piece.
    public mutating func write(contentsOf newBytes: [UInt8]) {
        guard makeRoom(for: newBytes.count) else { return }
        bytes += newBytes
    }

    /// Writes a text and the zero that ends it (`MSG_WriteString`).
    ///
    /// - Parameter text: The text. A zero in it would end it early.
    public mutating func write(_ text: String) {
        write(contentsOf: text.latin1Bytes + [0])
    }

    /// Writes one coordinate in eighths of a unit (`MSG_WriteCoord`).
    ///
    /// - Parameter value: The coordinate. The part below an eighth is cut off, towards zero. One outside -4,096 to
    ///   4,095.875 comes out as another place.
    public mutating func writeCoordinate(_ value: Float) {
        write(Int16(truncatingIfNeeded: Int32(truncatingLikeX86: Double(value * 8))))
    }

    /// Writes the three coordinates of a place (`MSG_WritePos`).
    ///
    /// - Parameter position: The place.
    public mutating func writePosition(_ position: SIMD3<Float>) {
        writeCoordinate(position.x)
        writeCoordinate(position.y)
        writeCoordinate(position.z)
    }

    /// Writes an angle in 256 steps for the whole circle (`MSG_WriteAngle`).
    ///
    /// - Parameter degrees: The angle.
    public mutating func writeAngle(_ degrees: Float) {
        write(UInt8(truncatingIfNeeded: Int32(truncatingLikeX86: Double(degrees * 256 / 360))))
    }

    /// Writes an angle in 65,536 steps for the whole circle (`MSG_WriteAngle16`).
    ///
    /// - Parameter degrees: The angle.
    public mutating func writePreciseAngle(_ degrees: Float) {
        write(UInt16(truncatingIfNeeded: Int32(truncatingLikeX86: Double(degrees * 65536 / 360))))
    }

    /// Writes the number of the table's direction that comes nearest (`MSG_WriteDir`).
    ///
    /// - Parameter direction: The direction, of any length. None, or one of no length, becomes direction 0.
    public mutating func writeDirection(_ direction: SIMD3<Float>?) {
        var best = 0
        var bestProduct: Float = 0
        if let direction {
            for index in 0..<ByteDirections.count {
                let candidate = ByteDirections.vectors[index]
                let product = direction.x * candidate.x + direction.y * candidate.y + direction.z * candidate.z
                if product > bestProduct {
                    bestProduct = product
                    best = index
                }
            }
        }
        write(UInt8(best))
    }
}
