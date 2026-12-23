// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Assets
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Ogg Vorbis")
struct VorbisTests {
    /// Half a second at 22,050 Hz with a tone of 440 Hz on the left and one of 1,000 Hz on the right, both an eighth
    /// as strong as they can be.
    ///
    /// ffmpeg's own encoder made it, which is another one than that of the retail music, and it lost a part of the right
    /// tone. The decoder of macOS gives the same samples as the port, to within 0.0000002.
    private let bytes: [UInt8]

    /// Reads the file.
    ///
    /// - Throws: An error if it isn't there.
    init() throws {
        let folder = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Fixtures")
        bytes = [UInt8](try Data(contentsOf: folder.appending(path: "two-tones.ogg")))
    }

    /// Plays a track to its end.
    ///
    /// - Parameter track: The track.
    /// - Returns: The samples of each channel.
    private static func samples(of track: inout VorbisStream) -> [[Float]] {
        var samples = Array(repeating: [Float](), count: track.channelCount)
        while let block = track.nextBlock() {
            for (channel, part) in block.enumerated() { samples[channel] += part }
        }
        return samples
    }

    @Test("3.9: two tones, their length, and the same again after a restart")
    func tones() throws {
        var track = try VorbisStream(bytes, name: "two-tones.ogg")
        #expect(track.channelCount == 2 && track.sampleRate == 22_050 && track.sampleCount == 11_025)
        let samples = Self.samples(of: &track)
        #expect(samples.map(\.count) == [track.sampleCount, track.sampleCount])
        #expect(track.position == track.sampleCount && track.nextBlock() == nil)
        let tones: [(hertz: Double, strength: Double)] = [(440, 0.125), (1000, 0.1018)]
        for (channel, tone) in zip(samples, tones) {
            // The strength of the tone, whose phase isn't known.
            var (sine, cosine) = (0.0, 0.0)
            let part = channel[2205..<8820]
            for (index, sample) in part.enumerated() {
                let angle = Double(index) * tone.hertz / 22_050 * 2 * .pi
                sine += Double(sample) * sin(angle)
                cosine += Double(sample) * cos(angle)
            }
            #expect(abs(2 * hypot(sine, cosine) / Double(part.count) - tone.strength) < 0.0005)
        }
        track.restart()
        #expect(Self.samples(of: &track) == samples)
    }

    @Test("3.9: a damaged page, a missing page and a file that is cut short")
    func damagedPages() throws {
        for offset in stride(from: 0, to: bytes.count, by: 97) {
            var damaged = bytes
            damaged[offset] ^= 0x10
            #expect(throws: MalformedDataError.self, "\(offset)") { try VorbisStream(damaged, name: "") }
            #expect(throws: MalformedDataError.self, "\(offset)") {
                try VorbisStream(Array(bytes.prefix(offset)), name: "")
            }
        }
        #expect(try VorbisStream(OggRepair.repaired(bytes), name: "").sampleCount > 0)
        // The second page says that it goes on with a packet of the first, which has none left.
        let pages = bytes.indices.filter { bytes[$0...].starts(with: Array("OggS".utf8)) }
        var continued = bytes
        continued[pages[1] + 5] |= 1
        #expect(throws: MalformedDataError.self) { try VorbisStream(OggRepair.repaired(continued), name: "") }
    }

    @Test("T3.8: changed packets with right check values give an error or some sound")
    func changedPackets() {
        var random = SeededGenerator(seed: 39)
        for _ in 0..<400 {
            var damaged = bytes
            for _ in 0..<Int.random(in: 1...4, using: &random) {
                damaged[Int.random(in: 28..<bytes.count, using: &random)] = UInt8.random(in: 0...255, using: &random)
            }
            guard var track = try? VorbisStream(OggRepair.repaired(damaged), name: "") else { continue }
            var count = 0
            while let block = track.nextBlock() { count += block[0].count }
            #expect(count <= track.sampleCount)
        }
    }
}
