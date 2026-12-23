// SPDX-License-Identifier: GPL-2.0-or-later
// Netchan_OutOfBand of id's qcommon/net_chan.c.

/// Packets that belong to no connection, such as the question whether one may join.
///
/// Four bytes of 255 stand where the number of any other packet is.
///
/// ```swift
/// transport.send(ConnectionlessPacket.packet(with: Array("status".utf8)), to: server)
/// ```
public enum ConnectionlessPacket {
    /// What a packet begins with.
    private static let marker: [UInt8] = [255, 255, 255, 255]

    /// Returns a packet that belongs to no connection.
    ///
    /// - Parameter payload: What it says. More than 1,396 bytes don't fit, and are cut off.
    /// - Returns: The packet.
    public static func packet(with payload: [UInt8]) -> [UInt8] {
        marker + payload.prefix(MessageLimits.packetSize - marker.count)
    }

    /// Returns what a packet that belongs to no connection says.
    ///
    /// - Parameter packet: A packet.
    /// - Returns: What it says, or `nil` if it belongs to a connection.
    public static func payload(of packet: [UInt8]) -> [UInt8]? {
        packet.starts(with: marker) ? Array(packet.dropFirst(marker.count)) : nil
    }
}
