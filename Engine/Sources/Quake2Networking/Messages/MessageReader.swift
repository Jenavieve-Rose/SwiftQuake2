// SPDX-License-Identifier: GPL-2.0-or-later
// The MSG_Read functions of id's qcommon/common.c.
import Quake2Foundation

/// Reads the values of a message one after the other, as ``MessageWriter`` writes them.
///
/// Every message comes from another machine, so nothing in it is trusted. Where id's functions give -1 past the end
/// and the game acts on that, these throw a `MalformedDataError`, and the whole message is refused (bug B-5.4).
///
/// ```swift
/// var message = MessageReader(packet, name: "server message")
/// let level = try message.readInteger(as: UInt8.self)
/// let text = try message.readText()
/// ```
public struct MessageReader: Sendable {
    /// The bytes and the place in them.
    private var data: BinaryReader

    /// How many bytes the message has.
    private let count: Int

    /// Creates a reader at the start of a message.
    ///
    /// - Parameters:
    ///   - bytes: The message.
    ///   - name: What the message is, for errors.
    public init(_ bytes: [UInt8], name: String = "message") {
        data = BinaryReader(bytes, file: name)
        count = bytes.count
    }

    /// The place of the next value, in bytes from the start.
    public var position: Int {
        count - data.remainingCount
    }

    /// A Boolean value that indicates whether everything has been read.
    public var isAtEnd: Bool {
        data.remainingCount == 0
    }

    /// Reads an integer, lowest byte first (`MSG_ReadByte`, `MSG_ReadShort`, `MSG_ReadLong`).
    ///
    /// - Parameter type: The integer's type, such as `Int16.self`.
    /// - Returns: The integer.
    /// - Throws: `MalformedDataError` if the message ends first.
    public mutating func readInteger<Value: FixedWidthInteger>(
        as type: Value.Type
    ) throws(MalformedDataError) -> Value {
        try data.readInteger(as: type)
    }

    /// Reads all bits of a number (`MSG_ReadFloat`).
    ///
    /// - Returns: The number, which can be infinite or not a number.
    /// - Throws: `MalformedDataError` if the message ends first.
    public mutating func readFloat() throws(MalformedDataError) -> Float {
        try data.readFloat()
    }

    /// Reads some bytes (`MSG_ReadData`).
    ///
    /// - Parameter count: How many.
    /// - Returns: The bytes.
    /// - Throws: `MalformedDataError` if fewer are left.
    public mutating func readBytes(_ count: Int) throws(MalformedDataError) -> [UInt8] {
        Array(try data.readBytes(count))
    }

    /// Reads a text up to the zero that ends it (`MSG_ReadString`).
    ///
    /// For id's code the byte 255 ended a text too, and the rest of it was read as messages (bug B-5.3).
    ///
    /// - Returns: The text without its zero.
    /// - Throws: `MalformedDataError` if there is no zero.
    public mutating func readText() throws(MalformedDataError) -> String {
        try readText(upTo: [0])
    }

    /// Reads a text up to its first line feed or its end (`MSG_ReadStringLine`).
    ///
    /// - Returns: The line without what ended it.
    /// - Throws: `MalformedDataError` if there is neither.
    public mutating func readLine() throws(MalformedDataError) -> String {
        try readText(upTo: [0, UInt8(ascii: "\n")])
    }

    /// Reads bytes up to one that ends them.
    ///
    /// - Parameter ends: The bytes that end the text.
    /// - Returns: The text without its end, which has been read too.
    /// - Throws: `MalformedDataError` if there is no end.
    private mutating func readText(upTo ends: [UInt8]) throws(MalformedDataError) -> String {
        var text: [UInt8] = []
        while true {
            let byte = try readInteger(as: UInt8.self)
            if ends.contains(byte) { return String(latin1: text) }
            text.append(byte)
        }
    }

    /// Reads a coordinate (`MSG_ReadCoord`).
    ///
    /// - Returns: The coordinate, a multiple of an eighth.
    /// - Throws: `MalformedDataError` if the message ends first.
    public mutating func readCoordinate() throws(MalformedDataError) -> Float {
        Float(try readInteger(as: Int16.self)) * 0.125
    }

    /// Reads the three coordinates of a place (`MSG_ReadPos`).
    ///
    /// - Returns: The place.
    /// - Throws: `MalformedDataError` if the message ends first.
    public mutating func readPosition() throws(MalformedDataError) -> SIMD3<Float> {
        let x = try readCoordinate()
        let y = try readCoordinate()
        return SIMD3(x, y, try readCoordinate())
    }

    /// Reads an angle of 256 steps (`MSG_ReadAngle`).
    ///
    /// - Returns: The angle in degrees, from -180 up to but not including 180.
    /// - Throws: `MalformedDataError` if the message ends first.
    public mutating func readAngle() throws(MalformedDataError) -> Float {
        Float(try readInteger(as: Int8.self)) * (360 / 256)
    }

    /// Reads an angle of 65,536 steps (`MSG_ReadAngle16`).
    ///
    /// - Returns: The angle in degrees, from -180 up to but not including 180.
    /// - Throws: `MalformedDataError` if the message ends first.
    public mutating func readPreciseAngle() throws(MalformedDataError) -> Float {
        Float(try readInteger(as: Int16.self)) * (360 / 65536)
    }

    /// Reads the number of a direction (`MSG_ReadDir`).
    ///
    /// - Returns: The direction, of length 1.
    /// - Throws: `MalformedDataError` if there is no direction with that number, or the message ends first.
    public mutating func readDirection() throws(MalformedDataError) -> SIMD3<Float> {
        let index = Int(try readInteger(as: UInt8.self))
        guard index < ByteDirections.count else { throw malformed("there is no direction \(index)") }
        return ByteDirections.vectors[index]
    }

    /// Returns an error for a value that isn't allowed, with the place after it.
    ///
    /// - Parameter reason: What is wrong with the value.
    /// - Returns: The error, for the caller to throw.
    public func malformed(_ reason: String) -> MalformedDataError {
        data.malformed(reason)
    }
}
