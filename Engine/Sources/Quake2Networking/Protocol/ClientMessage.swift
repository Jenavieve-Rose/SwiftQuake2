// SPDX-License-Identifier: GPL-2.0-or-later
// clc_ops_e of id's qcommon/qcommon.h, CL_SendCmd of client/cl_input.c and SV_ExecuteClientMessage of
// server/sv_user.c, without what the server then does.
public import Quake2Collision
public import Quake2Foundation

/// One message from a client.
///
/// A packet holds any number of them, one after the other.
///
/// ```swift
/// for message in try ClientMessage.decode(packet, sequence: channel.incomingSequence) {
///     if case .command(let text) = message { run(text) }
/// }
/// ```
public enum ClientMessage: Sendable, Hashable {
    /// The byte that begins a message from a client (`clc_ops_e`).
    public enum Kind: UInt8, Sendable, CaseIterable {
        /// Never sent (`clc_bad`).
        case bad = 0

        /// Nothing (`clc_nop`).
        case nothing = 1

        /// What the player does (`clc_move`).
        case move = 2

        /// The player's name, skin and other settings (`clc_userinfo`).
        case userInfo = 3

        /// A command for the server (`clc_stringcmd`).
        case command = 4
    }

    /// Nothing.
    case nothing

    /// What the player does.
    case move(MoveMessage)

    /// The player's name, skin and other settings, as an info string.
    case userInfo(String)

    /// A command for the server, such as `say hello`.
    case command(String)

    /// The byte that begins the message.
    public var kind: Kind {
        switch self {
        case .nothing: .nothing
        case .move: .move
        case .userInfo: .userInfo
        case .command: .command
        }
    }

    /// Takes a client's packet apart.
    ///
    /// - Parameters:
    ///   - packet: The packet without its header.
    ///   - sequence: The packet's number, which the checksum of a move depends on.
    /// - Returns: The messages in it.
    /// - Throws: `MalformedDataError` if there is no such message, or the packet ends inside one.
    public static func decode(_ packet: [UInt8], sequence: UInt32) throws(MalformedDataError) -> [ClientMessage] {
        var reader = MessageReader(packet, name: "client message")
        var messages: [ClientMessage] = []
        while !reader.isAtEnd {
            let number = try reader.readInteger(as: UInt8.self)
            switch Kind(rawValue: number) {
            case .nothing: messages.append(.nothing)
            case .move: messages.append(.move(try MoveMessage(from: &reader, packet: packet, sequence: sequence)))
            case .userInfo: messages.append(.userInfo(try reader.readText()))
            case .command: messages.append(.command(try reader.readText()))
            case .bad, nil: throw reader.malformed("there is no message \(number)")
            }
        }
        return messages
    }
}

/// What a player does, with the two commands before it in case their packets were lost (`clc_move`).
///
/// ```swift
/// let move = MoveMessage(lastFrame: frame.number, commands: [oldest, old, new])
/// ```
public struct MoveMessage: Sendable, Hashable {
    /// The last frame that the client got, from which the next one can be described, or -1 for none.
    public let lastFrame: Int32

    /// The last three commands, the newest at the end.
    public let commands: [UserCommand]

    /// Whether the checksum was right.
    ///
    /// A server ignores the commands otherwise, and the rest of the packet.
    public let isGenuine: Bool

    /// How many commands a message has.
    public static let commandCount = 3

    /// Creates a message.
    ///
    /// - Parameters:
    ///   - lastFrame: The last frame that the client got, or -1.
    ///   - commands: The last three commands, the newest at the end. Missing ones do nothing.
    public init(lastFrame: Int32, commands: [UserCommand]) {
        self.lastFrame = lastFrame
        let missing = max(0, Self.commandCount - commands.count)
        self.commands = Array(repeating: UserCommand(), count: missing) + commands.suffix(Self.commandCount)
        isGenuine = true
    }

    /// Reads a message behind its first byte.
    ///
    /// - Parameters:
    ///   - message: The message.
    ///   - packet: All bytes of the packet.
    ///   - sequence: The packet's number.
    /// - Throws: `MalformedDataError` if the message ends first.
    init(from message: inout MessageReader, packet: [UInt8], sequence: UInt32) throws(MalformedDataError) {
        let checksum = try message.readInteger(as: UInt8.self)
        let start = message.position
        lastFrame = try message.readInteger(as: Int32.self)
        var commands: [UserCommand] = []
        for _ in 0..<Self.commandCount {
            commands.append(try message.readCommand(changedFrom: commands.last ?? UserCommand()))
        }
        self.commands = commands
        isGenuine = CommandChecksum.checksum(of: packet[start..<message.position], sequence: sequence) == checksum
    }

    /// Writes the message behind its first byte.
    ///
    /// - Parameters:
    ///   - message: The message.
    ///   - sequence: The number that the packet will have.
    func write(to message: inout MessageWriter, sequence: UInt32) {
        var body = MessageWriter()
        body.write(lastFrame)
        var last = UserCommand()
        for command in commands {
            body.write(command, changedFrom: last)
            last = command
        }
        message.write(CommandChecksum.checksum(of: body.bytes, sequence: sequence))
        message.write(contentsOf: body.bytes)
    }
}

extension MessageWriter {
    /// Writes a client's message with the byte that begins it.
    ///
    /// - Parameters:
    ///   - message: The message.
    ///   - sequence: The number that the packet will have, which the checksum of a move depends on.
    public mutating func write(_ message: ClientMessage, sequence: UInt32) {
        write(message.kind.rawValue)
        switch message {
        case .nothing: break
        case .move(let move): move.write(to: &self, sequence: sequence)
        case .userInfo(let text), .command(let text): write(text)
        }
    }
}
