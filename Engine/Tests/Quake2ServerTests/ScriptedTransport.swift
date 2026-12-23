// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Networking
import Synchronization

/// The server's end of a line that a test holds the other end of.
///
/// ```swift
/// transport.deliver(packet, from: client)
/// try await server.advance(by: 100, at: 100)
/// let answers = transport.takeSent()
/// ```
final class ScriptedTransport: DatagramTransport {
    /// What is on the line.
    private struct Line {
        /// The packets that the server hasn't taken yet.
        var arriving: [Datagram] = []

        /// What the server has sent, each with where it goes.
        var sent: [Datagram] = []
    }

    /// The line.
    private let line = Mutex(Line())

    /// Gives the server a packet.
    ///
    /// - Parameters:
    ///   - packet: The packet.
    ///   - sender: Where it comes from.
    func deliver(_ packet: [UInt8], from sender: NetAddress) {
        line.withLock { $0.arriving.append(Datagram(packet: packet, sender: sender)) }
    }

    /// Returns what the server has sent since the last call.
    ///
    /// - Returns: The packets. The sender of each is the address that it goes to.
    func takeSent() -> [Datagram] {
        line.withLock { line in
            defer { line.sent = [] }
            return line.sent
        }
    }

    func send(_ packet: [UInt8], to address: NetAddress) {
        line.withLock { $0.sent.append(Datagram(packet: packet, sender: address)) }
    }

    func receive() -> Datagram? {
        line.withLock { $0.arriving.isEmpty ? nil : $0.arriving.removeFirst() }
    }
}
