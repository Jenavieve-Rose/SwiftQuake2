// SPDX-License-Identifier: GPL-2.0-or-later
// netchan_t and the Netchan_ functions of id's qcommon/net_chan.c.

/// More waits to be sent reliably than there is room for, so the connection has to end.
///
/// ```swift
/// do { try channel.transmit(data, at: now) } catch { drop(client) }
/// ```
public struct ReliableOverflowError: Error, Hashable, CustomStringConvertible {
    /// Creates the error.
    public init() {}

    /// What happened.
    public var description: String {
        "too much is waiting to be sent reliably"
    }
}

/// One end of a connection, which numbers its packets and sends again what has to arrive (`netchan_t`).
///
/// A packet has two parts. The reliable one, from ``reliable``, comes again until the other end has it, and only
/// one is on its way at a time. The other one is sent once. Packets that come twice or too late are not taken.
///
/// A channel only makes packets and takes them. Sending them is up to a ``DatagramTransport``.
///
/// ```swift
/// var channel = NetChannel(as: .client, to: server, clientPort: 4711, at: now)
/// channel.reliable.write(.command("new"), sequence: channel.outgoingSequence)
/// transport.send(try channel.transmit([], at: now).packet, to: channel.remoteAddress)
/// ```
public struct NetChannel: Sendable, Hashable {
    /// Which end of the connection this is.
    public enum Side: Sendable, Hashable {
        /// The player's end, whose packets carry the number of the client.
        case client

        /// The server's end.
        case server
    }

    /// Which end this is.
    public let side: Side

    /// Where the other end is.
    public private(set) var remoteAddress: NetAddress

    /// A number that the client chose for itself (`qport`).
    ///
    /// Some routers change the port of a connection while it lasts. The server still knows the client by this number.
    public let clientPort: UInt16

    /// What waits to be sent reliably (`message`).
    public var reliable = MessageWriter(capacity: MessageLimits.reliableSize)

    /// The reliable part that is on its way, or nothing if the other end has it (`reliable_buf`).
    public private(set) var unacknowledged: [UInt8] = []

    /// How many packets were lost before the last one that came.
    public private(set) var dropped = 0

    /// When the last packet came, in milliseconds.
    public private(set) var lastReceived: Int32

    /// When the last packet was made, in milliseconds.
    public private(set) var lastSent: Int32 = 0

    /// The number of the last packet that came.
    public private(set) var incomingSequence: UInt32 = 0

    /// The number of the last packet that the other end has got (`incoming_acknowledged`).
    public private(set) var acknowledgedSequence: UInt32 = 0

    /// Which of two reliable parts in a row the other end got last (`incoming_reliable_acknowledged`).
    public private(set) var acknowledgedReliable = false

    /// Which of two reliable parts in a row came last (`incoming_reliable_sequence`).
    public private(set) var incomingReliable = false

    /// The number of the next packet.
    public private(set) var outgoingSequence: UInt32 = 1

    /// Which of two reliable parts in a row was sent last (`reliable_sequence`).
    public private(set) var outgoingReliable = false

    /// The number after that of the last packet with a reliable part (`last_reliable_sequence`).
    public private(set) var reliableSequence: UInt32 = 0

    /// The bit of a packet's number that says that there is a reliable part.
    private static let reliableBit: UInt32 = 1 << 31

    /// Opens a channel (`Netchan_Setup`).
    ///
    /// - Parameters:
    ///   - side: Which end this is.
    ///   - remoteAddress: Where the other end is.
    ///   - clientPort: The number that the client chose for itself.
    ///   - time: The time in milliseconds.
    public init(as side: Side, to remoteAddress: NetAddress, clientPort: UInt16, at time: Int32) {
        self.side = side
        self.remoteAddress = remoteAddress
        self.clientPort = clientPort
        lastReceived = time
    }

    /// Whether the other end has everything that was sent reliably, so that the next part can go (`Netchan_CanReliable`).
    public var canSendReliable: Bool {
        unacknowledged.isEmpty
    }
}

// MARK: - Sending

extension NetChannel {
    /// A packet that is ready to be sent.
    ///
    /// ```swift
    /// if transmission.leftOutUnreliable { print("Netchan_Transmit: dumped unreliable") }
    /// ```
    public struct Transmission: Sendable, Hashable {
        /// The packet with its header.
        public let packet: [UInt8]

        /// Whether there was no room for the unreliable part.
        public let leftOutUnreliable: Bool
    }

    /// Makes the next packet (`Netchan_Transmit`).
    ///
    /// - Parameters:
    ///   - unreliable: What is sent once, after the reliable part. It can be empty.
    ///   - time: The time in milliseconds.
    /// - Returns: The packet.
    /// - Throws: ``ReliableOverflowError`` if too much waited to be sent reliably. The connection can't go on.
    public mutating func transmit(
        _ unreliable: [UInt8], at time: Int32
    ) throws(ReliableOverflowError) -> Transmission {
        if reliable.hasOverflowed { throw ReliableOverflowError() }
        let hasReliable = startReliablePart()
        var packet = MessageWriter()
        packet.write(Self.word(outgoingSequence, bit: hasReliable))
        packet.write(Self.word(incomingSequence, bit: incomingReliable))
        outgoingSequence &+= 1
        lastSent = time
        if side == .client { packet.write(clientPort) }
        if hasReliable {
            packet.write(contentsOf: unacknowledged)
            reliableSequence = outgoingSequence
        }
        let fits = unreliable.count <= packet.remainingCapacity
        if fits { packet.write(contentsOf: unreliable) }
        return Transmission(packet: packet.bytes, leftOutUnreliable: !fits)
    }

    /// Decides whether the next packet has a reliable part, and takes what waits if nothing is on its way.
    ///
    /// - Returns: `true` if it has one: a new one, or one that got lost.
    private mutating func startReliablePart() -> Bool {
        let isLost = acknowledgedSequence > reliableSequence && acknowledgedReliable != outgoingReliable
        guard unacknowledged.isEmpty, !reliable.bytes.isEmpty else { return isLost }
        unacknowledged = reliable.bytes
        reliable.removeAll()
        outgoingReliable.toggle()
        return true
    }

    /// Returns a number and a bit as they stand in a header.
    ///
    /// - Parameters:
    ///   - sequence: The number, of which 31 bits count.
    ///   - bit: The bit in front of it.
    /// - Returns: Both in one.
    private static func word(_ sequence: UInt32, bit: Bool) -> UInt32 {
        sequence & ~reliableBit | (bit ? reliableBit : 0)
    }
}

// MARK: - Receiving

extension NetChannel {
    /// What became of a packet that came.
    ///
    /// ```swift
    /// if case .payload(let bytes, _) = channel.receive(packet, at: now) { decode(bytes) }
    /// ```
    public enum Reception: Sendable, Hashable {
        /// It is the newest so far. These are the messages in it, and the number of packets lost before it.
        case payload([UInt8], dropped: Int)

        /// It came twice, or after a newer one, and is not taken.
        case stale(sequence: UInt32)

        /// It ends inside its header, and is not taken.
        case tooShort
    }

    /// A packet's header.
    private struct Header {
        /// The packet's number, with the bit for a reliable part.
        let sequence: UInt32

        /// The number of the last packet that its sender got, with the bit of the last reliable part.
        let acknowledgement: UInt32

        /// The client's number for itself, if the client sent the packet.
        let clientPort: UInt16?

        /// What is behind the header.
        let payload: [UInt8]

        /// Reads a header.
        ///
        /// id's code took -1 for what was missing. So one packet of a few bytes, which anyone could send, set the
        /// number of the last packet to the highest one, and nothing was taken after it (bug B-5.4).
        ///
        /// - Parameters:
        ///   - packet: The packet.
        ///   - side: Which end reads it.
        init?(of packet: [UInt8], at side: Side) {
            var reader = MessageReader(packet, name: "packet")
            do {
                sequence = try reader.readInteger(as: UInt32.self)
                acknowledgement = try reader.readInteger(as: UInt32.self)
                clientPort = side == .server ? try reader.readInteger(as: UInt16.self) : nil
            } catch {
                return nil
            }
            payload = Array(packet[reader.position...])
        }
    }

    /// Returns whether a packet belongs to this connection.
    ///
    /// - Parameters:
    ///   - packet: The packet.
    ///   - address: Where it comes from. A server doesn't look at the port, which a router can change, but at the
    ///     number that the client chose.
    /// - Returns: `true` if it does.
    public func owns(_ packet: [UInt8], from address: NetAddress) -> Bool {
        guard let header = Header(of: packet, at: side) else { return false }
        switch side {
        case .client: return address == remoteAddress
        case .server: return address.host == remoteAddress.host && header.clientPort == clientPort
        }
    }

    /// Sends to another address from now on, because a router has changed the client's port.
    ///
    /// - Parameter address: The address that a packet of this connection came from.
    public mutating func follow(to address: NetAddress) {
        remoteAddress = address
    }

    /// Takes a packet of this connection (`Netchan_Process`).
    ///
    /// - Parameters:
    ///   - packet: The packet.
    ///   - time: The time in milliseconds.
    /// - Returns: What is in it, or why it isn't taken. A packet that isn't taken changes nothing.
    public mutating func receive(_ packet: [UInt8], at time: Int32) -> Reception {
        guard let header = Header(of: packet, at: side) else { return .tooShort }
        let sequence = header.sequence & ~Self.reliableBit
        guard sequence > incomingSequence else { return .stale(sequence: sequence) }
        dropped = Int(sequence - incomingSequence) - 1
        incomingSequence = sequence
        acknowledgedSequence = header.acknowledgement & ~Self.reliableBit
        acknowledgedReliable = header.acknowledgement & Self.reliableBit != 0
        if acknowledgedReliable == outgoingReliable { unacknowledged = [] }
        if header.sequence & Self.reliableBit != 0 { incomingReliable.toggle() }
        lastReceived = time
        return .payload(header.payload, dropped: dropped)
    }
}
