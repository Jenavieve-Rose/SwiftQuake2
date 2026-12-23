// SPDX-License-Identifier: GPL-2.0-or-later
// SV_WritePlayerstateToClient of id's server/sv_ents.c, and CL_ParsePlayerstate of client/cl_ents.c.
import Quake2Foundation

/// What has changed in a player's state since one that the receiver has.
///
/// ```swift
/// PlayerDelta(from: old, to: new).write(to: &message)
/// ```
public struct PlayerDelta: Sendable, Hashable {
    /// Which values have changed, but for the statistics.
    public let fields: PlayerFields

    /// Which statistics have changed, one bit for each.
    public let statisticFields: UInt32

    /// A state in which those values are right.
    ///
    /// The others mean nothing.
    public let values: PlayerState

    /// Finds what has changed.
    ///
    /// - Parameters:
    ///   - old: The state that the receiver has. Without one, everything is described from nothing.
    ///   - new: The state that it should have.
    public init(from old: PlayerState = PlayerState(), to new: PlayerState) {
        fields = PlayerFields.table.changes(from: old, to: new)
        var statisticFields: UInt32 = 0
        for index in 0..<PlayerState.statisticCount where old.statistics[index] != new.statistics[index] {
            statisticFields |= 1 << UInt32(index)
        }
        self.statisticFields = statisticFields
        values = new
    }

    /// Reads a change.
    ///
    /// - Parameter message: The message, right behind the number of its kind.
    /// - Throws: `MalformedDataError` if there is no such way to move, or the message ends first.
    init(from message: inout MessageReader) throws(MalformedDataError) {
        fields = PlayerFields(rawValue: try message.readInteger(as: UInt16.self))
        var values = PlayerState()
        try PlayerFields.table.read(fields, into: &values, from: &message)
        statisticFields = try message.readInteger(as: UInt32.self)
        for index in 0..<PlayerState.statisticCount where statisticFields >> UInt32(index) & 1 != 0 {
            values.statistics[index] = try message.readInteger(as: Int16.self)
        }
        self.values = values
    }

    /// Returns what the receiver makes of a state that it has.
    ///
    /// - Parameter old: The state that the change was made from.
    /// - Returns: The new state.
    public func applied(to old: PlayerState = PlayerState()) -> PlayerState {
        var state = old
        PlayerFields.table.copy(fields, from: values, to: &state)
        for index in 0..<PlayerState.statisticCount where statisticFields >> UInt32(index) & 1 != 0 {
            state.statistics[index] = values.statistics[index]
        }
        return state
    }

    /// Writes the change.
    ///
    /// - Parameter message: The message, which has the number of its kind already.
    public func write(to message: inout MessageWriter) {
        message.write(fields.rawValue)
        PlayerFields.table.write(fields, of: values, to: &message)
        message.write(statisticFields)
        for index in 0..<PlayerState.statisticCount where statisticFields >> UInt32(index) & 1 != 0 {
            message.write(values.statistics[index])
        }
    }
}

extension MessageReader {
    /// Reads what has changed in a player's state.
    ///
    /// - Returns: The change.
    /// - Throws: `MalformedDataError` if there is no such way to move, or the message ends first.
    public mutating func readPlayerDelta() throws(MalformedDataError) -> PlayerDelta {
        try PlayerDelta(from: &self)
    }
}
