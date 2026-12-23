// SPDX-License-Identifier: GPL-2.0-or-later
// Section 4.2 of the Vorbis I specification of Xiph.Org.
import Quake2Foundation

/// What the headers of a Vorbis stream say about its packets.
///
/// ```swift
/// let setup = try VorbisSetup(packets, file: reader)
/// ```
struct VorbisSetup: Sendable {
    /// How the channels of a packet belong together.
    struct Mapping: Sendable {
        /// The channels of one floor and one residue.
        struct Part: Sendable {
            /// The floor.
            let floor: Int

            /// The residue.
            let residue: Int
        }

        /// The pairs of channels of which one holds the larger value and the other the difference.
        let couplings: [(magnitude: Int, angle: Int)]

        /// The part that each channel belongs to.
        let partOfChannel: [Int]

        /// The parts.
        let parts: [Part]
    }

    /// The kind of a packet.
    struct Mode: Sendable {
        /// Whether the block has the larger of the two sizes.
        let isLong: Bool

        /// The mapping.
        let mapping: Int
    }

    /// The most channels that music may have.
    static let maximumChannelCount = 2

    /// The number of channels.
    let channelCount: Int

    /// The number of samples for each second.
    let sampleRate: Int

    /// The transforms for the smaller and the larger block.
    let transforms: [VorbisTransform]

    /// The codebooks.
    let books: [VorbisCodebook]

    /// The floors.
    let floors: [VorbisFloor]

    /// The residues.
    let residues: [VorbisResidue]

    /// The mappings.
    let mappings: [Mapping]

    /// The modes.
    let modes: [Mode]

    /// Reads the three headers.
    ///
    /// - Parameters:
    ///   - packets: The packets of the file.
    ///   - file: A reader for the file, for errors.
    /// - Throws: `MalformedDataError` if this isn't Vorbis with one or two channels, or if a header is damaged.
    init(_ packets: OggPackets, file: BinaryReader) throws(MalformedDataError) {
        var header = try Self.header(1, at: 0, of: packets, file)
        guard try header.read(32) == 0 else { throw header.malformed("the version of Vorbis is unknown") }
        channelCount = try header.read(8)
        sampleRate = try header.read(32)
        guard (1...Self.maximumChannelCount).contains(channelCount), (1...192_000).contains(sampleRate) else {
            throw header.malformed("\(channelCount) channels at \(sampleRate) Hz can't be played")
        }
        // Three bit rates, which are only hints.
        for _ in 0..<3 { _ = try header.read(32) }
        let small = try header.read(4)
        let large = try header.read(4)
        guard (6...13).contains(small), (small...13).contains(large), try header.readFlag() else {
            throw header.malformed("the sizes of the blocks are wrong")
        }
        transforms = [small, large].map { VorbisTransform(blockSize: 1 << $0) }
        // The second header has the title and the like.
        _ = try Self.header(3, at: 1, of: packets, file)

        var reader = try Self.header(5, at: 2, of: packets, file)
        var books: [VorbisCodebook] = []
        for _ in 0..<(try reader.read(8)) + 1 { books.append(try VorbisCodebook(&reader)) }
        // Times, of which the format never had any.
        for _ in 0..<(try reader.read(6)) + 1 {
            guard try reader.read(16) == 0 else { throw reader.malformed("a time isn't zero") }
        }
        var floors: [VorbisFloor] = []
        for _ in 0..<(try reader.read(6)) + 1 {
            floors.append(try VorbisFloor(&reader, bookCount: books.count))
        }
        var residues: [VorbisResidue] = []
        for _ in 0..<(try reader.read(6)) + 1 { residues.append(try VorbisResidue(&reader, books: books)) }
        var mappings: [Mapping] = []
        for _ in 0..<(try reader.read(6)) + 1 {
            mappings.append(
                try Mapping(
                    &reader, channelCount: channelCount, floorCount: floors.count, residueCount: residues.count))
        }
        var modes: [Mode] = []
        for _ in 0..<(try reader.read(6)) + 1 {
            let isLong = try reader.readFlag()
            guard try reader.read(32) == 0 else { throw reader.malformed("a mode has an unknown window") }
            modes.append(
                Mode(isLong: isLong, mapping: try reader.readIndex(8, below: mappings.count, of: "mapping")))
        }
        guard try reader.readFlag() else { throw reader.malformed("the setup has no end") }
        (self.books, self.floors, self.residues) = (books, floors, residues)
        (self.mappings, self.modes) = (mappings, modes)
    }

    /// Returns a reader for a header.
    ///
    /// - Parameters:
    ///   - kind: The number of the kind of header.
    ///   - index: The position of its packet.
    ///   - packets: The packets.
    ///   - file: A reader for the file, for errors.
    /// - Returns: The reader after the kind and the word `vorbis`.
    /// - Throws: `MalformedDataError` if the packet isn't such a header.
    private static func header(
        _ kind: UInt8, at index: Int, of packets: OggPackets, _ file: BinaryReader
    ) throws(MalformedDataError) -> VorbisHeaderReader {
        let magic = [kind] + Array("vorbis".utf8)
        guard index < packets.packets.count else { throw file.malformed("a header is missing") }
        let range = packets.packets[index].range
        guard packets.payload[range].starts(with: magic) else { throw file.malformed("it is not Vorbis") }
        let bits = VorbisBitReader(packets.payload, range: range.lowerBound + magic.count..<range.upperBound)
        return VorbisHeaderReader(bits, file: file)
    }

    /// The number of bits for a packet's mode.
    var modeBits: Int {
        VorbisCodebook.bitWidth(of: modes.count - 1)
    }

    /// Reads the mode of a packet.
    ///
    /// - Parameter bits: A reader at the start of the packet.
    /// - Returns: The mode, or `nil` if the packet holds no sound.
    func mode(from bits: inout VorbisBitReader) -> Mode? {
        guard bits.read(1) == 0, let index = bits.read(modeBits), index < modes.count else { return nil }
        return modes[index]
    }
}

extension VorbisSetup.Mapping {
    /// Reads a mapping from the setup header.
    ///
    /// - Parameters:
    ///   - reader: A reader at the mapping.
    ///   - channelCount: The number of channels.
    ///   - floorCount: The number of floors.
    ///   - residueCount: The number of residues.
    /// - Throws: `MalformedDataError` if the mapping is damaged.
    fileprivate init(
        _ reader: inout VorbisHeaderReader, channelCount: Int, floorCount: Int, residueCount: Int
    ) throws(MalformedDataError) {
        guard try reader.read(16) == 0 else { throw reader.malformed("a mapping has an unknown type") }
        let partCount = try reader.readFlag() ? reader.read(4) + 1 : 1
        var couplings: [(magnitude: Int, angle: Int)] = []
        if try reader.readFlag() {
            let channelBits = VorbisCodebook.bitWidth(of: channelCount - 1)
            for _ in 0..<(try reader.read(8)) + 1 {
                let magnitude = try reader.readIndex(channelBits, below: channelCount, of: "channel")
                let angle = try reader.readIndex(channelBits, below: channelCount, of: "channel")
                guard magnitude != angle else { throw reader.malformed("a channel is coupled with itself") }
                couplings.append((magnitude, angle))
            }
        }
        guard try reader.read(2) == 0 else { throw reader.malformed("a mapping has reserved bits") }
        var partOfChannel = Array(repeating: 0, count: channelCount)
        if partCount > 1 {
            for channel in 0..<channelCount {
                partOfChannel[channel] = try reader.readIndex(4, below: partCount, of: "part of a mapping")
            }
        }
        var parts: [Part] = []
        for _ in 0..<partCount {
            // The number of a time, which isn't used.
            _ = try reader.read(8)
            let floor = try reader.readIndex(8, below: floorCount, of: "floor")
            parts.append(Part(floor: floor, residue: try reader.readIndex(8, below: residueCount, of: "residue")))
        }
        (self.couplings, self.partOfChannel, self.parts) = (couplings, partOfChannel, parts)
    }
}
