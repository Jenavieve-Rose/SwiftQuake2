// SPDX-License-Identifier: GPL-2.0-or-later

/// What carries packets between a client and a server.
///
/// A transport promises nothing: packets can get lost, come twice or come in another order. ``NetChannel`` puts
/// that right for what has to arrive.
///
/// ```swift
/// while let datagram = transport.receive() { handle(datagram.packet, from: datagram.sender) }
/// ```
public protocol DatagramTransport: Sendable {
    /// Sends a packet, without waiting for anything.
    ///
    /// - Parameters:
    ///   - packet: The packet with its header, at most 1,400 bytes.
    ///   - address: Where it goes.
    func send(_ packet: [UInt8], to address: NetAddress)

    /// Returns the next packet that has come.
    ///
    /// - Returns: The packet and its sender, or `nil` if there is none.
    func receive() -> Datagram?
}

/// A packet that has come, and where it is from.
///
/// ```swift
/// let datagram = Datagram(packet: [1, 2], sender: .loopback)
/// ```
public struct Datagram: Sendable, Hashable {
    /// The packet with its header.
    public let packet: [UInt8]

    /// Where it is from.
    public let sender: NetAddress

    /// Creates a datagram.
    ///
    /// - Parameters:
    ///   - packet: The packet with its header.
    ///   - sender: Where it is from.
    public init(packet: [UInt8], sender: NetAddress) {
        self.packet = packet
        self.sender = sender
    }
}
