// SPDX-License-Identifier: GPL-2.0-or-later
// netadr_t of id's qcommon/qcommon.h.

/// Where a packet comes from or goes to (`netadr_t`).
///
/// ```swift
/// let server = NetAddress(host: .ipv4(192, 168, 0, 2), port: 27910)
/// ```
public struct NetAddress: Sendable, Hashable {
    /// A machine.
    public enum Host: Sendable, Hashable {
        /// This program itself, when the client and the server run in it together.
        case loopback

        /// A machine on an IPv4 network, by the four numbers of its address.
        case ipv4(UInt8, UInt8, UInt8, UInt8)
    }

    /// The machine.
    public var host: Host

    /// The port on it.
    public var port: UInt16

    /// This program itself.
    public static let loopback = NetAddress(host: .loopback, port: 0)

    /// Creates an address.
    ///
    /// - Parameters:
    ///   - host: The machine.
    ///   - port: The port on it.
    public init(host: Host, port: UInt16) {
        self.host = host
        self.port = port
    }
}
