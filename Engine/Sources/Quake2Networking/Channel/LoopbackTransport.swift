// SPDX-License-Identifier: GPL-2.0-or-later
// NET_SendLoopPacket and NET_GetLoopPacket of id's win32/net_wins.c.
import Synchronization

/// One end of a connection inside the program, for a player who plays alone.
///
/// Only the last four packets are kept each way, as in id's code. If one side doesn't look for longer, it has lost
/// the older ones, just as on a network.
///
/// ```swift
/// let ends = LoopbackTransport.pair()
/// ends.client.send(packet, to: .loopback)
/// ends.server.receive()
/// ```
public final class LoopbackTransport: DatagramTransport {
    /// Packets on their way in one direction.
    private final class Lane: Sendable {
        /// How many packets are kept (`MAX_LOOPBACK`).
        private static let capacity = 4

        /// The packets, the oldest first.
        private let packets = Mutex<[[UInt8]]>([])

        /// Adds a packet.
        ///
        /// The oldest one goes if there are too many.
        ///
        /// - Parameter packet: The packet.
        func append(_ packet: [UInt8]) {
            packets.withLock { packets in
                packets.append(packet)
                if packets.count > Self.capacity { packets.removeFirst() }
            }
        }

        /// Takes the oldest packet.
        ///
        /// - Returns: The packet, or `nil` if there is none.
        func next() -> [UInt8]? {
            packets.withLock { $0.isEmpty ? nil : $0.removeFirst() }
        }
    }

    /// The packets to the other end.
    private let outgoing: Lane

    /// The packets from the other end.
    private let incoming: Lane

    /// Creates an end.
    ///
    /// - Parameters:
    ///   - outgoing: The packets to the other end.
    ///   - incoming: The packets from the other end.
    private init(outgoing: Lane, incoming: Lane) {
        self.outgoing = outgoing
        self.incoming = incoming
    }

    /// Creates both ends of a connection.
    ///
    /// - Returns: The end of the client and that of the server.
    public static func pair() -> (client: LoopbackTransport, server: LoopbackTransport) {
        let toServer = Lane()
        let toClient = Lane()
        return (
            LoopbackTransport(outgoing: toServer, incoming: toClient),
            LoopbackTransport(outgoing: toClient, incoming: toServer)
        )
    }

    /// Sends a packet to the other end.
    ///
    /// - Parameters:
    ///   - packet: The packet.
    ///   - address: Ignored, because there is only one other end.
    public func send(_ packet: [UInt8], to address: NetAddress) {
        outgoing.append(packet)
    }

    /// Returns the next packet from the other end.
    ///
    /// - Returns: The packet, or `nil` if there is none.
    public func receive() -> Datagram? {
        incoming.next().map { Datagram(packet: $0, sender: .loopback) }
    }
}
