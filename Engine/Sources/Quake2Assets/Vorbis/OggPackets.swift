// SPDX-License-Identifier: GPL-2.0-or-later
// id's engine played the tracks of the CD, so this follows the Ogg specification of Xiph.Org (RFC 3533).
import Quake2Foundation

/// The packets of the first stream in an Ogg file.
///
/// ```swift
/// let packets = try OggPackets(bytes, name: "02.ogg")
/// let header = packets.payload[packets.packets[0].range]
/// ```
struct OggPackets {
    /// A packet, which can come from more than one page.
    struct Packet {
        /// Where its bytes lie in ``OggPackets/payload``.
        let range: Range<Int>

        /// The number of samples up to the end of this packet, if it is the last one that ends in its page.
        var position: Int?
    }

    /// What the start of a page says.
    private struct PageHeader {
        /// The size of the fixed part in bytes.
        static let size = 27

        /// Whether the page starts with the rest of a packet.
        let isContinued: Bool

        /// Whether the page is the last of its stream.
        let isLast: Bool

        /// The number of samples up to the end of the page's last whole packet, or -1 if no packet ends in it.
        let position: Int

        /// The number of the stream.
        let stream: UInt32

        /// The check value of the page.
        let checksum: UInt32

        /// The sizes of the pieces of packets.
        ///
        /// A piece of less than 255 bytes ends its packet.
        let pieces: [UInt8]
    }

    /// The remainders for the check value of a page, whose polynomial is 0x04C11DB7.
    private static let remainders: [UInt32] = (0..<256).map { byte in
        (0..<8).reduce(UInt32(byte) << 24) { value, _ in value << 1 ^ (value >> 31) &* 0x04C1_1DB7 }
    }

    /// The bytes of all packets, one after the other.
    let payload: [UInt8]

    /// The packets in their order.
    let packets: [Packet]

    /// Finds the packets.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if a page is damaged or cut short, or if a packet's start or end is missing.
    init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        var reader = BinaryReader(bytes, file: name, section: "Ogg pages")
        var payload: [UInt8] = []
        payload.reserveCapacity(bytes.count)
        var packets: [Packet] = []
        var stream: UInt32?
        var start = 0
        var isLast = false
        while !isLast, reader.remainingCount > 0 {
            let offset = bytes.count - reader.remainingCount
            let header = try Self.header(from: &reader)
            let contents = try reader.readBytes(header.pieces.reduce(0) { $0 + Int($1) })
            let page = bytes[offset..<bytes.count - reader.remainingCount]
            guard Self.checksum(of: page) == header.checksum else {
                throw reader.malformed("the page at \(offset) is damaged")
            }
            // Pages of other streams can lie between those of this one.
            guard header.stream == stream ?? header.stream else { continue }
            stream = header.stream
            guard header.isContinued == (start < payload.count) else {
                throw reader.malformed("a part of a packet is missing before the page at \(offset)")
            }
            var end = payload.count
            payload.append(contentsOf: contents)
            let countBefore = packets.count
            for piece in header.pieces {
                end += Int(piece)
                guard piece < 255 else { continue }
                packets.append(Packet(range: start..<end, position: nil))
                start = end
            }
            if packets.count > countBefore, header.position >= 0 {
                packets[packets.count - 1].position = header.position
            }
            isLast = header.isLast
        }
        self.payload = payload
        self.packets = packets
    }

    /// Reads the start of a page.
    ///
    /// - Parameter reader: A reader at the page.
    /// - Returns: What it says.
    /// - Throws: `MalformedDataError` if there is no page.
    private static func header(from reader: inout BinaryReader) throws(MalformedDataError) -> PageHeader {
        guard try reader.readBytes(4).elementsEqual("OggS".utf8), try reader.readInteger(as: UInt8.self) == 0 else {
            throw reader.malformed("there is no Ogg page")
        }
        let flags = try reader.readInteger(as: UInt8.self)
        let position = Int(try reader.readInteger(as: Int64.self))
        let stream = try reader.readInteger(as: UInt32.self)
        // The number of the page, which the check for missing pieces makes needless.
        _ = try reader.readInteger(as: UInt32.self)
        let checksum = try reader.readInteger(as: UInt32.self)
        let pieceCount = Int(try reader.readInteger(as: UInt8.self))
        let pieces = Array(try reader.readBytes(pieceCount))
        return PageHeader(
            isContinued: flags & 1 != 0, isLast: flags & 4 != 0, position: position, stream: stream,
            checksum: checksum, pieces: pieces)
    }

    /// Returns the check value of a page.
    ///
    /// - Parameter page: The whole page. The four bytes that hold the check value count as zeros.
    /// - Returns: The check value.
    private static func checksum(of page: ArraySlice<UInt8>) -> UInt32 {
        let remainders = remainders
        let stored = page.startIndex + 22..<page.startIndex + 26
        var value: UInt32 = 0
        for index in page.indices {
            let byte = stored.contains(index) ? 0 : page[index]
            value = value << 8 ^ remainders[Int(UInt8(truncatingIfNeeded: value >> 24) ^ byte)]
        }
        return value
    }
}
