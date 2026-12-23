// SPDX-License-Identifier: GPL-2.0-or-later
// CL_ParseServerMessage of id's client/cl_parse.c, without what the client then does.
public import Quake2Foundation

/// Takes a server's packets apart.
///
/// It remembers the protocol that the server named, because the packets of the oldest demos lack one byte. A packet
/// with anything in it that isn't allowed is refused as a whole, before any of it can act (bug B-5.4).
///
/// ```swift
/// var decoder = ServerMessageDecoder(accepting: .live)
/// let messages = try decoder.decode(packet)
/// ```
public struct ServerMessageDecoder: Sendable {
    /// Where the packets come from, which decides about the protocols that are allowed.
    public enum Source: Sendable {
        /// A server that runs now.
        case live

        /// A demo, which can be from any release of the game.
        case recorded
    }

    /// Where the packets come from.
    private let source: Source

    /// The protocol that the server named, or today's until it has.
    public private(set) var version = ProtocolVersion.current

    /// Creates a decoder for a new connection.
    ///
    /// - Parameter source: Where the packets come from.
    public init(accepting source: Source) {
        self.source = source
    }

    /// Takes a packet apart.
    ///
    /// - Parameter packet: The packet without its header.
    /// - Returns: The messages in it.
    /// - Throws: `MalformedDataError` if there is anything in it that isn't allowed.
    public mutating func decode(_ packet: [UInt8]) throws(MalformedDataError) -> [ServerMessage] {
        var reader = MessageReader(packet, name: "server message")
        var version = version
        var messages: [ServerMessage] = []
        while !reader.isAtEnd {
            let number = try reader.readInteger(as: UInt8.self)
            guard let kind = ServerMessage.Kind(rawValue: number) else {
                throw reader.malformed("there is no message \(number)")
            }
            let message = try reader.readMessage(kind, version: version)
            if case .serverData(let data) = message {
                version = data.version
                guard accepts(version) else { throw reader.malformed("protocol \(version.rawValue) isn't supported") }
            }
            messages.append(message)
        }
        self.version = version
        return messages
    }

    /// Returns whether packets of a protocol are taken.
    ///
    /// - Parameter version: The protocol.
    /// - Returns: `true` if they are.
    private func accepts(_ version: ProtocolVersion) -> Bool {
        switch source {
        case .live: version == .current
        case .recorded: ProtocolVersion.recorded.contains(version.rawValue)
        }
    }
}

extension MessageReader {
    /// Reads what follows the first byte of a server's message.
    ///
    /// - Parameters:
    ///   - kind: What the first byte said.
    ///   - version: The server's protocol.
    /// - Returns: The message.
    /// - Throws: `MalformedDataError` if there is anything in it that isn't allowed.
    fileprivate mutating func readMessage(
        _ kind: ServerMessage.Kind, version: ProtocolVersion
    ) throws(MalformedDataError) -> ServerMessage {
        switch kind {
        case .playerFlash: return .playerFlash(try PlayerFlashMessage(from: &self))
        case .monsterFlash: return .monsterFlash(try MonsterFlashMessage(from: &self))
        case .temporaryEntity: return .temporaryEntity(try TemporaryEntity(from: &self))
        case .layout: return .layout(try readText())
        case .inventory: return .inventory(try readInventory())
        case .nothing: return .nothing
        case .disconnect: return .disconnect
        case .reconnect: return .reconnect
        case .sound: return .sound(try SoundMessage(from: &self))
        case .print:
            let level = PrintLevel(rawValue: try readInteger(as: UInt8.self))
            return .print(level, try readText())
        case .commands: return .commands(try readText())
        case .serverData: return .serverData(try ServerData(from: &self))
        case .configString:
            let index = try ConfigStringIndex(from: &self)
            return .configString(index, try readText())
        case .baseline: return .baseline(try readBaseline())
        case .centerPrint: return .centerPrint(try readText())
        case .download: return .download(try DownloadPiece(from: &self))
        case .frame: return .frame(try FrameMessage(from: &self, version: version))
        case .bad, .playerInfo, .entities, .entityChanges:
            throw malformed("message \(kind.rawValue) is out of place")
        }
    }

    /// Reads how many of each thing the player carries (`CL_ParseInventory`).
    ///
    /// - Returns: The 256 numbers.
    /// - Throws: `MalformedDataError` if the message ends first.
    private mutating func readInventory() throws(MalformedDataError) -> [Int16] {
        var counts: [Int16] = []
        for _ in 0..<MessageLimits.itemCount { counts.append(try readInteger(as: Int16.self)) }
        return counts
    }

    /// Reads what an entity is like when it comes into view (`CL_ParseBaseline`).
    ///
    /// - Returns: The description from nothing.
    /// - Throws: `MalformedDataError` if there is no such entity, or the message ends first.
    private mutating func readBaseline() throws(MalformedDataError) -> EntityDelta {
        guard case .changed(let delta) = try readEntityChange() else { throw malformed("a baseline without an entity") }
        return delta
    }

    /// Reads the number of an entity that is on its own, not in a frame.
    ///
    /// - Returns: The number.
    /// - Throws: `MalformedDataError` if there is no such entity, or the message ends first.
    mutating func readEntityNumber() throws(MalformedDataError) -> EntityNumber {
        let index = Int(try readInteger(as: Int16.self))
        guard let number = EntityNumber(index) else { throw malformed("there is no entity \(index)") }
        return number
    }
}
