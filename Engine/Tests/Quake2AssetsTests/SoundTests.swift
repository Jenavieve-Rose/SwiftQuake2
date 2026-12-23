// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Sounds")
struct SoundTests {
    /// Returns a part of a WAV file.
    ///
    /// - Parameters:
    ///   - name: Its four letters.
    ///   - count: The length that it gives, or `nil` for the right one.
    ///   - contents: Its contents.
    /// - Returns: The part, filled up to an even length.
    static func chunk(_ name: String, count: Int32? = nil, _ contents: [UInt8]) -> [UInt8] {
        var chunk = ByteBuilder()
        chunk.append(text: name)
        chunk.append(count ?? Int32(contents.count))
        chunk.append(bytes: contents)
        chunk.pad(toMultipleOf: 2)
        return chunk.bytes
    }

    /// Returns a WAV file.
    ///
    /// - Parameters:
    ///   - format: The kind of samples, 1 for plain ones.
    ///   - channels: The number of channels.
    ///   - rate: The number of samples a second.
    ///   - bits: The size of a sample.
    ///   - chunks: The parts after the format.
    /// - Returns: The file.
    static func wav(
        format: Int16 = 1, channels: Int16 = 1, rate: Int32 = 22_050, bits: Int16 = 16, _ chunks: [UInt8]...
    ) -> [UInt8] {
        var header = ByteBuilder()
        header.append(shorts: [format, channels])
        header.append(integers: [rate, rate * 2])
        header.append(shorts: [2, bits])
        let parts = Self.chunk("fmt ", header.bytes) + chunks.joined()
        return Self.chunk("RIFF", Array("WAVE".utf8) + parts)
    }

    /// Returns a cue point.
    ///
    /// - Parameter start: The sample it stands at.
    /// - Returns: The part.
    static func cue(_ start: Int32) -> [UInt8] {
        var contents = ByteBuilder()
        contents.append(integers: [1, 1, 0, 0, 0, 0, start])
        return chunk("cue ", contents.bytes)
    }

    /// Returns the list in which Cool Edit writes a loop's length.
    ///
    /// - Parameters:
    ///   - length: The length in samples.
    ///   - kind: The four letters after it.
    /// - Returns: The part.
    static func list(_ length: Int32, kind: String = "mark") -> [UInt8] {
        var contents = ByteBuilder()
        contents.append(text: "adtlltxt")
        contents.append(integers: [20, 1, length])
        contents.append(text: kind)
        contents.append(integers: [0, 0])
        return chunk("LIST", contents.bytes)
    }

    /// The samples 1, -2, 3 and -4 in 16 bits.
    private static let data = chunk("data", [1, 0, 0xFE, 0xFF, 3, 0, 0xFC, 0xFF])

    @Test("3.6: samples of 16 and of 8 bits")
    func samples() throws {
        let sound = try WAVSound(Self.wav(Self.data), name: "test.wav")
        #expect(sound.samples == .sixteenBit([1, -2, 3, -4]))
        #expect(sound.rate == 22_050 && sound.loopStart == nil)
        // The byte that fills up the odd length can be missing.
        let small = Self.wav(rate: 11_025, bits: 8, Self.chunk("data", [128, 0, 255]).dropLast())
        #expect(try WAVSound(small, name: "").samples == .eightBit([0, -128, 127]))
    }

    @Test("3.6: loops, with and without a length")
    func loops() throws {
        let open = try WAVSound(Self.wav(Self.cue(1), Self.data), name: "")
        #expect(open.loopStart == 1 && open.samples.count == 4)
        let marked = try WAVSound(Self.wav(Self.cue(1), Self.list(2), Self.data), name: "")
        #expect(marked.loopStart == 1 && marked.samples == .sixteenBit([1, -2, 3]))
        let other = try WAVSound(Self.wav(Self.data, Self.cue(0), Self.list(2, kind: "rgn ")), name: "")
        #expect(other.loopStart == 0 && other.samples.count == 4)
        let whole = try WAVSound(Self.wav(Self.cue(0), Self.list(0), Self.data), name: "")
        #expect(whole.loopStart == 0 && whole.samples.count == 4)
        // A list in front of the cue point says nothing about it.
        #expect(try WAVSound(Self.wav(Self.list(2), Self.cue(1), Self.data), name: "").samples.count == 4)
    }

    @Test("B-3.4: what no part needs can be wrong, as in id's code")
    func harmlessDamage() throws {
        for rest in [Self.chunk("junk", count: 99, [1, 2]), [1, 2, 3], Self.chunk("junk", count: -1, [])] {
            #expect(try WAVSound(Self.wav(Self.data, rest), name: "").samples.count == 4)
        }
    }

    @Test("B-3.4, B-3.7: a sound of another kind, one cut short, and loops that never end")
    func damage() {
        let files = [
            Self.wav(format: 2, Self.data), Self.wav(channels: 2, Self.data), Self.wav(rate: 0, Self.data),
            Self.wav(rate: -1, Self.data), Self.wav(bits: 0, Self.data), Self.wav(bits: 24, Self.data),
            Self.wav(Self.chunk("data", count: 10, [1, 2])), Self.wav(Self.chunk("data", count: -2, [1, 2])),
            Self.wav(Self.chunk("data", [])), Self.wav(), Self.wav(Self.chunk("junk", count: -20, []), Self.data),
            Self.wav(Self.cue(4), Self.data), Self.wav(Self.cue(-5), Self.data),
            Self.wav(Self.cue(1), Self.list(4), Self.data), Self.wav(Self.cue(1), Self.list(0), Self.data),
            Self.wav(Self.cue(1), Self.list(-1), Self.data), Self.wav(Self.chunk("cue ", [1, 0]), Self.data),
            Self.chunk("RIFF", Array("WAVE".utf8) + Self.data), Array("RIFF".utf8), [],
            Self.chunk("RIFF", Array("AVI ".utf8) + Self.data),
        ]
        for (index, file) in files.enumerated() {
            #expect(throws: MalformedDataError.self, "\(index)") { try WAVSound(file, name: "") }
        }
    }
}
