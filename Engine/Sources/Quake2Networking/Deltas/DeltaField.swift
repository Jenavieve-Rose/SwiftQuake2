// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation

/// One entry of a delta codec's table: a value of a state, the bits that announce it, and how it is packed.
///
/// ```swift
/// let gravity = DeltaField<PlayerState, PlayerFields>(.gravity, \.movement.gravity, .integer)
/// ```
struct DeltaField<State: Sendable, Fields: OptionSet & Sendable>: Sendable where Fields.Element == Fields {
    /// Every bit that can announce the value.
    let bits: Fields

    /// Returns the bits to send for a new state after an old one, or none.
    let change: @Sendable (_ old: State, _ new: State) -> Fields

    /// Writes the value in the form that the bits announce.
    let write: @Sendable (_ state: State, _ fields: Fields, _ message: inout MessageWriter) -> Void

    /// Reads the value in the form that the bits announce.
    let read:
        @Sendable (_ state: inout State, _ fields: Fields, _ message: inout MessageReader) throws(MalformedDataError)
            -> Void

    /// Copies the value from one state to another.
    let copy: @Sendable (_ source: State, _ target: inout State) -> Void

    /// Creates an entry for a value that has one form.
    ///
    /// - Parameters:
    ///   - bits: The bit that announces it. Values that are always sent together share one.
    ///   - path: Where the value is in the state.
    ///   - format: How it is packed.
    ///   - rule: When it is sent. By default, when it has changed.
    init<Value: Equatable>(
        _ bits: Fields, _ path: any WritableKeyPath<State, Value> & Sendable, _ format: WireFormat<Value>,
        when rule: (@Sendable (_ old: State, _ new: State) -> Bool)? = nil
    ) {
        self.bits = bits
        change = { old, new in
            let isSent = rule.map { $0(old, new) } ?? (old[keyPath: path] != new[keyPath: path])
            return isSent ? bits : []
        }
        write = { state, _, message in format.write(state[keyPath: path], &message) }
        read = { (state, _, message) throws(MalformedDataError) in state[keyPath: path] = try format.read(&message) }
        copy = { source, target in target[keyPath: path] = source[keyPath: path] }
    }

    /// Creates an entry for a number that takes one, two or four bytes, whichever is enough.
    ///
    /// - Parameters:
    ///   - narrow: The bit that announces one byte.
    ///   - wide: The bit that announces two bytes. Both bits together announce four.
    ///   - path: Where the number is in the state.
    ///   - wideLimit: The first number that needs four bytes.
    init(
        narrow: Fields, wide: Fields, _ path: any WritableKeyPath<State, UInt32> & Sendable, wideLimit: UInt32
    ) {
        let both = narrow.union(wide)
        bits = both
        change = { old, new in
            let number = new[keyPath: path]
            if number == old[keyPath: path] { return [] }
            if number <= UInt8.max { return narrow }
            return number < wideLimit ? wide : both
        }
        write = { state, fields, message in
            let number = state[keyPath: path]
            if fields.isSuperset(of: both) {
                message.write(number)
            } else if fields.isSuperset(of: narrow) {
                message.write(UInt8(truncatingIfNeeded: number))
            } else {
                message.write(UInt16(truncatingIfNeeded: number))
            }
        }
        read = { (state, fields, message) throws(MalformedDataError) in
            if fields.isSuperset(of: both) {
                state[keyPath: path] = try message.readInteger(as: UInt32.self)
            } else if fields.isSuperset(of: narrow) {
                state[keyPath: path] = UInt32(try message.readInteger(as: UInt8.self))
            } else {
                state[keyPath: path] = UInt32(try message.readInteger(as: UInt16.self))
            }
        }
        copy = { source, target in target[keyPath: path] = source[keyPath: path] }
    }
}

/// The values of a state in the order in which id's protocol sends them.
///
/// Each delta codec has one such table, and everything the codec does goes through it: finding what has changed,
/// writing it, reading it, and putting it into an older state.
///
/// ```swift
/// let fields = PlayerFields.table.changes(from: old, to: new)
/// PlayerFields.table.write(fields, of: new, to: &message)
/// ```
struct DeltaTable<State: Sendable, Fields: OptionSet & Sendable>: Sendable where Fields.Element == Fields {
    /// The entries in wire order.
    let entries: [DeltaField<State, Fields>]

    /// Returns the bits of everything that has to be sent.
    ///
    /// - Parameters:
    ///   - old: The state that the receiver has.
    ///   - new: The state that it should have.
    /// - Returns: The bits.
    func changes(from old: State, to new: State) -> Fields {
        var fields: Fields = []
        for entry in entries { fields.formUnion(entry.change(old, new)) }
        return fields
    }

    /// Writes the values that some bits announce.
    ///
    /// - Parameters:
    ///   - fields: The bits.
    ///   - state: The state that has the values.
    ///   - message: The message, which has the bits already.
    func write(_ fields: Fields, of state: State, to message: inout MessageWriter) {
        for entry in entries where !fields.isDisjoint(with: entry.bits) { entry.write(state, fields, &message) }
    }

    /// Reads the values that some bits announce.
    ///
    /// - Parameters:
    ///   - fields: The bits.
    ///   - state: The state that gets the values.
    ///   - message: The message, right behind the bits.
    /// - Throws: `MalformedDataError` if the message ends first, or a value isn't allowed.
    func read(
        _ fields: Fields, into state: inout State, from message: inout MessageReader
    ) throws(MalformedDataError) {
        for entry in entries where !fields.isDisjoint(with: entry.bits) { try entry.read(&state, fields, &message) }
    }

    /// Copies the values that some bits announce.
    ///
    /// - Parameters:
    ///   - fields: The bits.
    ///   - source: The state that has the values.
    ///   - target: The state that gets them.
    func copy(_ fields: Fields, from source: State, to target: inout State) {
        for entry in entries where !fields.isDisjoint(with: entry.bits) { entry.copy(source, &target) }
    }
}
