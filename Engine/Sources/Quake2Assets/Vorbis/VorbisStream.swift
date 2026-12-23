// SPDX-License-Identifier: GPL-2.0-or-later
// Section 4.3 of the Vorbis I specification of Xiph.Org. id's engine played the tracks of the CD instead.
public import Quake2Foundation

/// Music: a track of the CD as an Ogg Vorbis file.
///
/// It holds the packed file and unpacks a short block each time it is asked, so a track of five minutes needs no more
/// memory than its file. ``restart()`` plays it again without a gap, as the CD did for a map's track.
///
/// ```swift
/// var track = try VorbisStream(bytes, name: "music/02.ogg")
/// while let block = try track.nextBlock() { play(left: block[0], right: block[1]) }
/// ```
public struct VorbisStream: Sendable {
    /// The number of packets before the first one with sound.
    private static let headerCount = 3

    /// The number of channels, 1 or 2.
    public var channelCount: Int { setup.channelCount }

    /// The number of samples for each second.
    public var sampleRate: Int { setup.sampleRate }

    /// The number of samples in each channel of the whole track.
    public let sampleCount: Int

    /// The number of samples that were read from each channel.
    public private(set) var position = 0

    /// What the headers say.
    private let setup: VorbisSetup

    /// The packets.
    private let packets: OggPackets

    /// The position of the next packet.
    private var nextPacket = Self.headerCount

    /// The second half of each channel's last block, which overlaps with the next one.
    private var tail: [[Float]] = []

    /// Starts a track.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if this isn't Ogg Vorbis with one or two channels, or if it is damaged.
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        packets = try OggPackets(bytes, name: name)
        setup = try VorbisSetup(packets, file: BinaryReader(bytes, file: name, section: "Vorbis"))
        sampleCount = Self.sampleCount(of: packets, setup)
    }

    /// Counts the samples of a track without unpacking them.
    ///
    /// - Parameters:
    ///   - packets: The packets.
    ///   - setup: What the headers say.
    /// - Returns: The number of samples up to the position that the last page gives, or all there are if it gives none.
    private static func sampleCount(of packets: OggPackets, _ setup: VorbisSetup) -> Int {
        var count = 0
        var lastSize: Int?
        // A track that was cut out of a longer one doesn't start at 0.
        var start: Int?
        var end: Int?
        for packet in packets.packets.dropFirst(headerCount) {
            var bits = VorbisBitReader(packets.payload, range: packet.range)
            if let mode = setup.mode(from: &bits) {
                let size = setup.transforms[mode.isLong ? 1 : 0].blockSize
                if let lastSize { count += (lastSize + size) / 4 }
                lastSize = size
            }
            guard let position = packet.position else { continue }
            if start == nil { start = max(position - count, 0) }
            end = position
        }
        guard let start, let end else { return count }
        return min(count, max(end - start, 0))
    }

    /// Goes back to the start.
    public mutating func restart() {
        nextPacket = Self.headerCount
        position = 0
        tail = []
    }

    /// Unpacks the next block.
    ///
    /// - Returns: The samples of each channel, mostly from -1 to 1, or `nil` at the end of the track.
    public mutating func nextBlock() -> [[Float]]? {
        while position < sampleCount, nextPacket < packets.packets.count {
            var bits = VorbisBitReader(packets.payload, range: packets.packets[nextPacket].range)
            nextPacket += 1
            guard let mode = setup.mode(from: &bits) else { continue }
            let last = tail
            let blocks = setup.blocks(from: &bits, mode: mode)
            tail = blocks.map { Array($0[($0.count / 2)...]) }
            // The first block only starts the overlap.
            guard !last.isEmpty else { continue }
            let samples = zip(last, blocks).map { setup.overlap($0, $1) }
            let count = min(samples[0].count, sampleCount - position)
            position += count
            return samples.map { $0.count == count ? $0 : Array($0.prefix(count)) }
        }
        return nil
    }
}

extension VorbisSetup {
    /// Unpacks the blocks of a packet.
    ///
    /// - Parameters:
    ///   - bits: A reader after the packet's mode.
    ///   - mode: The mode.
    /// - Returns: The samples of each channel, without a window.
    fileprivate func blocks(from bits: inout VorbisBitReader, mode: Mode) -> [[Float]] {
        // A long block also says how long its neighbours are, which the neighbours do themselves.
        if mode.isLong { _ = bits.read(2) }
        let transform = transforms[mode.isLong ? 1 : 0]
        let mapping = mappings[mode.mapping]
        let count = transform.blockSize / 2
        let heights = mapping.partOfChannel.map { part in
            floors[mapping.parts[part].floor].heights(from: &bits, books: books)
        }
        var hasDetail = heights.map { $0 != nil }
        for (magnitude, angle) in mapping.couplings where hasDetail[magnitude] || hasDetail[angle] {
            hasDetail[magnitude] = true
            hasDetail[angle] = true
        }
        var spectra = heights.map { _ in Array(repeating: Float(0), count: count) }
        for (index, part) in mapping.parts.enumerated() {
            let channels = mapping.partOfChannel.indices.filter { mapping.partOfChannel[$0] == index }
            let details = residues[part.residue].spectra(
                from: &bits, isUsed: channels.map { hasDetail[$0] }, count: count, books: books)
            for (channel, detail) in zip(channels, details) { spectra[channel] = detail }
        }
        for (magnitude, angle) in mapping.couplings.reversed() {
            Self.decouple(&spectra, magnitude: magnitude, angle: angle)
        }
        return spectra.indices.map { channel in
            guard let heights = heights[channel] else { return Array(repeating: 0, count: count * 2) }
            floors[mapping.parts[mapping.partOfChannel[channel]].floor]
                .apply(heights, to: &spectra[channel], count: count)
            return transform.samples(of: spectra[channel])
        }
    }

    /// Turns the larger value and the difference into the values of two channels (section 4.3.5).
    ///
    /// - Parameters:
    ///   - spectra: The spectra of all channels.
    ///   - magnitude: The channel with the larger value.
    ///   - angle: The channel with the difference.
    private static func decouple(_ spectra: inout [[Float]], magnitude: Int, angle: Int) {
        for index in spectra[magnitude].indices {
            let value = spectra[magnitude][index]
            let difference = spectra[angle][index]
            let other = (value > 0) == (difference > 0) ? value - difference : value + difference
            spectra[magnitude][index] = difference > 0 ? value : other
            spectra[angle][index] = difference > 0 ? other : value
        }
    }

    /// Joins the second half of a block with the first half of the next one.
    ///
    /// - Parameters:
    ///   - last: The second half of the block before.
    ///   - block: The whole next block.
    /// - Returns: The samples from the middle of the one to the middle of the other.
    fileprivate func overlap(_ last: [Float], _ block: [Float]) -> [Float] {
        let half = block.count / 2
        // The smaller of the two blocks sets the length of the overlap.
        let size = min(last.count, half)
        let window = transforms[size * 2 == transforms[0].blockSize ? 0 : 1].window
        let lead = (last.count - size) / 2
        let offset = (half - size) / 2
        var samples = Array(last[..<lead])
        samples.reserveCapacity((last.count + half) / 2)
        for index in 0..<size {
            let falling = last[lead &+ index] * window[size &- 1 &- index]
            samples.append(falling + block[offset &+ index] * window[index])
        }
        samples.append(contentsOf: block[(offset + size)..<half])
        return samples
    }
}
