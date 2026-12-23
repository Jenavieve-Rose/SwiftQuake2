// SPDX-License-Identifier: GPL-2.0-or-later
// MSG_WriteDeltaEntity of id's qcommon/common.c, and CL_ParseEntityBits and CL_ParseDelta of client/cl_ents.c.
import Quake2Foundation

/// What has changed in an entity since a state that the receiver has.
///
/// ```swift
/// if let delta = EntityDelta(from: old, to: new) {
///     delta.write(to: &message)
/// }
/// ```
public struct EntityDelta: Sendable, Hashable {
    /// Which entity it is.
    public let number: EntityNumber

    /// Which values have changed.
    public let fields: EntityFields

    /// A state in which those values are right.
    ///
    /// The others mean nothing.
    public let values: EntityState

    /// Finds what has changed.
    ///
    /// The result is `nil` if there is nothing to send. That goes for the world too, which is never sent.
    ///
    /// - Parameters:
    ///   - old: The state that the receiver has.
    ///   - new: The state that it should have. The number is taken from it.
    ///   - isNew: Whether the receiver didn't see the entity before, so that it must be told the old place too.
    ///   - isForced: Whether to send something even if nothing has changed.
    public init?(from old: EntityState, to new: EntityState, isNew: Bool = false, isForced: Bool = false) {
        guard new.number != .world else { return nil }
        var fields = EntityFields.table.changes(from: old, to: new)
        if isNew { fields.insert(.oldOrigin) }
        if fields.isEmpty && !isForced { return nil }
        // id's code did this first, and then took it for a change (bug B-5.5).
        if new.number.index > UInt8.max { fields.insert(.wideNumber) }
        self.init(number: new.number, fields: fields, values: new)
    }

    /// Creates a change from its parts.
    ///
    /// - Parameters:
    ///   - number: Which entity it is.
    ///   - fields: Which values have changed.
    ///   - values: A state with those values.
    private init(number: EntityNumber, fields: EntityFields, values: EntityState) {
        self.number = number
        self.fields = fields
        self.values = values
    }

    /// Returns what the receiver makes of a state that it has.
    ///
    /// - Parameter old: The state that the change was made from.
    /// - Returns: The new state. Unless the message brought an old place, that is where the entity was.
    public func applied(to old: EntityState) -> EntityState {
        var state = old
        state.number = number
        state.oldOrigin = old.origin
        state.event = .none
        EntityFields.table.copy(fields, from: values, to: &state)
        return state
    }

    /// Writes the change.
    ///
    /// - Parameter message: The message.
    public func write(to message: inout MessageWriter) {
        message.write(fields, for: number)
        EntityFields.table.write(fields, of: values, to: &message)
    }

    /// Reads the values of a change whose bits and number have been read.
    ///
    /// - Parameters:
    ///   - fields: The bits.
    ///   - number: The number.
    ///   - message: The message, right behind the number.
    /// - Throws: `MalformedDataError` if the message ends first.
    init(
        fields: EntityFields, number: EntityNumber, from message: inout MessageReader
    ) throws(MalformedDataError) {
        var values = EntityState(number: number)
        try EntityFields.table.read(fields, into: &values, from: &message)
        self.init(number: number, fields: fields, values: values)
    }
}

/// What a frame says about one entity.
///
/// ```swift
/// while let change = try message.readEntityChange() {
///     if case .removed(let number) = change { known[number] = nil }
/// }
/// ```
public enum EntityChange: Sendable, Hashable {
    /// The entity is gone.
    case removed(EntityNumber)

    /// The entity is new, or something about it is.
    case changed(EntityDelta)

    /// Which entity it is.
    public var number: EntityNumber {
        switch self {
        case .removed(let number): number
        case .changed(let delta): delta.number
        }
    }
}

extension MessageWriter {
    /// Writes the bits of an entity's change, in as few bytes as they need, and its number.
    ///
    /// - Parameters:
    ///   - fields: The bits, without those that say how many bytes there are.
    ///   - number: The entity's number.
    fileprivate mutating func write(_ fields: EntityFields, for number: EntityNumber) {
        var bits = fields
        if bits.rawValue >> 24 != 0 {
            bits.formUnion([.hasSecondByte, .hasThirdByte, .hasFourthByte])
        } else if bits.rawValue >> 16 != 0 {
            bits.formUnion([.hasSecondByte, .hasThirdByte])
        } else if bits.rawValue >> 8 != 0 {
            bits.insert(.hasSecondByte)
        }
        write(UInt8(truncatingIfNeeded: bits.rawValue))
        if bits.contains(.hasSecondByte) { write(UInt8(truncatingIfNeeded: bits.rawValue >> 8)) }
        if bits.contains(.hasThirdByte) { write(UInt8(truncatingIfNeeded: bits.rawValue >> 16)) }
        if bits.contains(.hasFourthByte) { write(UInt8(truncatingIfNeeded: bits.rawValue >> 24)) }
        if bits.contains(.wideNumber) {
            write(UInt16(truncatingIfNeeded: number.index))
        } else {
            write(UInt8(truncatingIfNeeded: number.index))
        }
    }

    /// Writes what a frame says about one entity.
    ///
    /// - Parameter change: The change.
    public mutating func write(_ change: EntityChange) {
        switch change {
        case .removed(let number):
            write(number.index > UInt8.max ? [.isRemoved, .wideNumber] : .isRemoved, for: number)
        case .changed(let delta):
            delta.write(to: &self)
        }
    }
}

extension MessageReader {
    /// Reads what a frame says about one entity.
    ///
    /// - Returns: The change, or `nil` for the number 0 that ends the list.
    /// - Throws: `MalformedDataError` if there is no such entity, or the message ends first.
    public mutating func readEntityChange() throws(MalformedDataError) -> EntityChange? {
        let (fields, number) = try readEntityHeader()
        if number == .world { return nil }
        if fields.contains(.isRemoved) { return .removed(number) }
        return .changed(try EntityDelta(fields: fields, number: number, from: &self))
    }

    /// Reads the bits and the number of an entity's change (`CL_ParseEntityBits`).
    ///
    /// - Returns: The bits, without those that say how many bytes there are, and the number.
    /// - Throws: `MalformedDataError` if there is no such entity, or the message ends first.
    mutating func readEntityHeader() throws(MalformedDataError) -> (fields: EntityFields, number: EntityNumber) {
        var bits = UInt32(try readInteger(as: UInt8.self))
        let markers: [(marker: EntityFields, shift: UInt32)] = [
            (.hasSecondByte, 8), (.hasThirdByte, 16), (.hasFourthByte, 24),
        ]
        for (marker, shift) in markers where bits & marker.rawValue != 0 {
            bits |= UInt32(try readInteger(as: UInt8.self)) << shift
        }
        let fields = EntityFields(rawValue: bits)
        let index: Int
        if fields.contains(.wideNumber) {
            index = Int(try readInteger(as: Int16.self))
        } else {
            index = Int(try readInteger(as: UInt8.self))
        }
        guard let number = EntityNumber(index) else { throw malformed("there is no entity \(index)") }
        return (fields.subtracting([.hasSecondByte, .hasThirdByte, .hasFourthByte]), number)
    }
}
