// SPDX-License-Identifier: GPL-2.0-or-later
// The CM_ bits of id's qcommon/qcommon.h, with MSG_WriteDeltaUsercmd and MSG_ReadDeltaUsercmd of common.c.
public import Quake2Collision
public import Quake2Foundation

/// Which values of a command a message brings (`CM_`).
///
/// ```swift
/// let fields = CommandFields.table.changes(from: old, to: new)
/// ```
struct CommandFields: OptionSet, Sendable, Hashable {
    /// The set as id's bits.
    let rawValue: UInt8

    /// The pitch (`CM_ANGLE1`).
    static let pitch = CommandFields(rawValue: 1 << 0)

    /// The yaw (`CM_ANGLE2`).
    static let yaw = CommandFields(rawValue: 1 << 1)

    /// The roll (`CM_ANGLE3`).
    static let roll = CommandFields(rawValue: 1 << 2)

    /// How fast to walk ahead (`CM_FORWARD`).
    static let forward = CommandFields(rawValue: 1 << 3)

    /// How fast to step to the side (`CM_SIDE`).
    static let side = CommandFields(rawValue: 1 << 4)

    /// How fast to go up (`CM_UP`).
    static let up = CommandFields(rawValue: 1 << 5)

    /// The keys that shoot or use something (`CM_BUTTONS`).
    static let buttons = CommandFields(rawValue: 1 << 6)

    /// The number that the game does something with (`CM_IMPULSE`).
    static let impulse = CommandFields(rawValue: 1 << 7)

    /// Every value that has a bit, in the order in which the protocol sends them.
    static let table = DeltaTable<UserCommand, CommandFields>(entries: [
        DeltaField(.pitch, \.angles.x, .integer),
        DeltaField(.yaw, \.angles.y, .integer),
        DeltaField(.roll, \.angles.z, .integer),
        DeltaField(.forward, \.forward, .integer),
        DeltaField(.side, \.side, .integer),
        DeltaField(.up, \.up, .integer),
        DeltaField(.buttons, \.buttons, .integer),
        DeltaField(.impulse, \.impulse, .integer),
    ])
}

extension MessageWriter {
    /// Writes what has changed in a command, and how long and how bright it is.
    ///
    /// - Parameters:
    ///   - command: The command.
    ///   - old: The command before it.
    public mutating func write(_ command: UserCommand, changedFrom old: UserCommand) {
        let fields = CommandFields.table.changes(from: old, to: command)
        write(fields.rawValue)
        CommandFields.table.write(fields, of: command, to: &self)
        write(command.milliseconds)
        write(command.lightLevel)
    }
}

extension MessageReader {
    /// Reads a command.
    ///
    /// - Parameter old: The command before it.
    /// - Returns: The command.
    /// - Throws: `MalformedDataError` if the message ends first.
    public mutating func readCommand(changedFrom old: UserCommand) throws(MalformedDataError) -> UserCommand {
        let fields = CommandFields(rawValue: try readInteger(as: UInt8.self))
        var command = old
        try CommandFields.table.read(fields, into: &command, from: &self)
        command.milliseconds = try readInteger(as: UInt8.self)
        command.lightLevel = try readInteger(as: UInt8.self)
        return command
    }
}
