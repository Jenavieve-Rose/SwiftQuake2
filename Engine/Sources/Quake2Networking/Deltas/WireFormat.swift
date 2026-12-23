// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation

/// How one value of a state is packed into a message, in both directions.
///
/// The tables of the delta codecs name one for each of their fields, so that writing and reading can't disagree.
///
/// ```swift
/// var message = MessageWriter()
/// WireFormat.quarters.write(1.5, &message)  // the byte 6
/// ```
struct WireFormat<Value: Sendable>: Sendable {
    /// Writes a value.
    let write: @Sendable (Value, inout MessageWriter) -> Void

    /// Reads a value, or throws if it isn't one.
    let read: @Sendable (inout MessageReader) throws(MalformedDataError) -> Value
}

extension WireFormat where Value: FixedWidthInteger {
    /// The integer as it is, lowest byte first.
    static var integer: Self {
        Self { value, message in
            message.write(value)
        } read: { (message) throws(MalformedDataError) in
            try message.readInteger(as: Value.self)
        }
    }
}

extension WireFormat where Value: RawRepresentable, Value.RawValue: FixedWidthInteger {
    /// The integer that stands for the value.
    ///
    /// One that stands for nothing is an error.
    static var rawValue: Self {
        Self { value, message in
            message.write(value.rawValue)
        } read: { (message) throws(MalformedDataError) in
            let number = try message.readInteger(as: Value.RawValue.self)
            guard let value = Value(rawValue: number) else {
                throw message.malformed("\(Value.self) has no value \(number)")
            }
            return value
        }
    }
}

extension WireFormat<Float> {
    /// The most quarters that a signed byte holds, and the fewest.
    private static let quarterRange: ClosedRange<Float> = -128...127

    /// Eighths of a unit in 16 bits.
    static let coordinate = Self { value, message in
        message.writeCoordinate(value)
    } read: { (message) throws(MalformedDataError) in
        try message.readCoordinate()
    }

    /// An angle in 256 steps.
    static let angle = Self { value, message in
        message.writeAngle(value)
    } read: { (message) throws(MalformedDataError) in
        try message.readAngle()
    }

    /// An angle in 65,536 steps.
    static let preciseAngle = Self { value, message in
        message.writePreciseAngle(value)
    } read: { (message) throws(MalformedDataError) in
        try message.readPreciseAngle()
    }

    /// Quarters in a signed byte, from -32 to 31.75.
    ///
    /// A value beyond them comes out as another one.
    static let quarters = Self { value, message in
        message.write(Int8(truncatingIfNeeded: Int32(truncatingLikeX86: Double(value * 4))))
    } read: { (message) throws(MalformedDataError) in
        Float(try message.readInteger(as: Int8.self)) * 0.25
    }

    /// Quarters in a signed byte, where a value beyond them becomes the nearest one that fits (bug B-5.1).
    static let limitedQuarters = Self { value, message in
        let limited = min(max(value * 4, quarterRange.lowerBound), quarterRange.upperBound)
        message.write(Int8(truncatingIfNeeded: Int32(truncatingLikeX86: Double(limited))))
    } read: { (message) throws(MalformedDataError) in
        try quarters.read(&message)
    }

    /// A share from 0 to 1 in 255 steps.
    static let share = Self { value, message in
        message.write(UInt8(truncatingIfNeeded: Int32(truncatingLikeX86: Double(value * 255))))
    } read: { (message) throws(MalformedDataError) in
        Float(Double(try message.readInteger(as: UInt8.self)) / 255)
    }

    /// A whole number from 0 to 255.
    static let whole = Self { value, message in
        message.write(UInt8(truncatingIfNeeded: Int32(truncatingLikeX86: Double(value))))
    } read: { (message) throws(MalformedDataError) in
        Float(try message.readInteger(as: UInt8.self))
    }
}

extension WireFormat {
    /// Three values one after the other, each in the given format.
    ///
    /// - Parameter format: The format of each.
    /// - Returns: The format of all three.
    static func three<Scalar>(_ format: WireFormat<Scalar>) -> Self where Value == SIMD3<Scalar> {
        Self { value, message in
            format.write(value.x, &message)
            format.write(value.y, &message)
            format.write(value.z, &message)
        } read: { (message) throws(MalformedDataError) in
            let x = try format.read(&message)
            let y = try format.read(&message)
            return SIMD3(x, y, try format.read(&message))
        }
    }

    /// Four values one after the other, each in the given format.
    ///
    /// - Parameter format: The format of each.
    /// - Returns: The format of all four.
    static func four<Scalar>(_ format: WireFormat<Scalar>) -> Self where Value == SIMD4<Scalar> {
        Self { value, message in
            for index in 0..<4 { format.write(value[index], &message) }
        } read: { (message) throws(MalformedDataError) in
            let x = try format.read(&message)
            let y = try format.read(&message)
            let z = try format.read(&message)
            return SIMD4(x, y, z, try format.read(&message))
        }
    }
}
