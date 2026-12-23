// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Assets
import Quake2Foundation
import Quake2TestSupport
import Testing

/// A decoder with a small file that it accepts.
///
/// ```swift
/// try Decoder.map.decode(Decoder.map.validFile())
/// ```
enum Decoder: CaseIterable {
    /// Maps.
    case map

    /// Pictures with a palette.
    case picture

    /// Textures.
    case texture

    /// Plain pictures in full colour.
    case sky

    /// Packed pictures in full colour.
    case packedSky

    /// Models.
    case model

    /// Sprites.
    case sprite

    /// Sounds.
    case sound

    /// Films.
    case cinematic

    /// Music, whose pages get right check values after the damage.
    case music

    /// Returns a file without a fault.
    ///
    /// - Returns: The file.
    /// - Throws: An error if the music's file isn't there.
    func validFile() throws -> [UInt8] {
        switch self {
        case .map: return BSPBuilder().bytes
        case .picture: return ImageTests.pcx(4, 2, [0xC3, 7, 9, 0xC1, 200, 0xC0, 50, 0xC3, 1])
        case .texture: return ImageTests.wal()
        case .sky: return ImageTests.tga(2, 32, Array(repeating: 5, count: 16))
        case .packedSky: return ImageTests.tga(10, 24, [0x82, 3, 2, 1, 4, 6, 5, 4])
        case .model: return MD2Builder().bytes
        case .sprite: return ModelTests.sprite()
        case .sound:
            return SoundTests.wav(SoundTests.cue(1), SoundTests.list(2), SoundTests.chunk("data", [1, 0, 2, 0, 3, 0]))
        case .cinematic:
            var film = CinematicTests.Film()
            film.add(command: 1, colors: Array(repeating: 3, count: 768), [0x53], sound: CinematicTests.sound(787))
            film.add([0xFF], sound: CinematicTests.sound(788))
            return film.bytes
        case .music:
            let folder = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Fixtures")
            return [UInt8](try Data(contentsOf: folder.appending(path: "two-tones.ogg")))
        }
    }

    /// Decodes a file to its end.
    ///
    /// - Parameter bytes: The file.
    /// - Throws: `MalformedDataError` if the decoder refuses it.
    func decode(_ bytes: [UInt8]) throws(MalformedDataError) {
        switch self {
        case .map:
            let map = try BSPFile(bytes, name: "")
            _ = try map.entities()
            for face in map.faces { _ = map.lightmapSize(of: face) }
        case .picture: _ = try PCXImage(bytes, name: "")
        case .texture: _ = try WALTexture(bytes, name: "")
        case .sky, .packedSky: _ = try TGAImage(bytes, name: "")
        case .model: _ = try MD2Model(bytes, name: "")
        case .sprite: _ = try SP2Sprite(bytes, name: "")
        case .sound: _ = try WAVSound(bytes, name: "")
        case .cinematic:
            var film = try CINStream(bytes, name: "")
            while try film.nextFrame() != nil {}
        case .music:
            var track = try VorbisStream(OggRepair.repaired(bytes), name: "")
            while track.nextBlock() != nil {}
        }
    }

    /// How many damaged files a test tries.
    ///
    /// Films and music take longer.
    var trialCount: Int {
        self == .cinematic || self == .music ? 150 : 3000
    }
}

@Suite("Hostile files")
struct HostileInputTests {
    @Test("T3.8: a file that is cut short is refused or decoded, never a crash", arguments: Decoder.allCases)
    func truncation(decoder: Decoder) throws {
        let file = try decoder.validFile()
        try decoder.decode(file)
        for count in stride(from: 0, to: file.count, by: max(1, file.count / decoder.trialCount)) {
            _ = try? decoder.decode(Array(file.prefix(count)))
        }
    }

    @Test("T3.8: random bytes in random places", arguments: Decoder.allCases)
    func randomBytes(decoder: Decoder) throws {
        let file = try decoder.validFile()
        var random = SeededGenerator(seed: 38)
        for _ in 0..<decoder.trialCount {
            var damaged = file
            for _ in 0..<Int.random(in: 1...8, using: &random) {
                // Half of the damage goes to the first bytes, which have the counts and the offsets.
                let limit = Bool.random(using: &random) ? min(file.count, 200) : file.count
                damaged[Int.random(in: 0..<limit, using: &random)] = UInt8.random(in: 0...255, using: &random)
            }
            _ = try? decoder.decode(damaged)
        }
    }

    @Test("T3.8: the largest and the smallest numbers in every place of the header", arguments: Decoder.allCases)
    func extremeNumbers(decoder: Decoder) throws {
        let file = try decoder.validFile()
        let step = decoder.trialCount < 1000 ? 4 : 1
        for offset in stride(from: 0, to: min(file.count - 4, 200), by: step) {
            for number in [UInt32.max, 0x7FFF_FFFF, 0x8000_0000, 0x7FFF, 0xFFFF, 0x0100_0000, 0] {
                var damaged = file
                for byte in 0..<4 { damaged[offset + byte] = UInt8(truncatingIfNeeded: number >> UInt32(byte * 8)) }
                _ = try? decoder.decode(damaged)
            }
        }
    }
}
