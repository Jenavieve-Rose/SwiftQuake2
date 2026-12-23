// SPDX-License-Identifier: GPL-2.0-or-later
// GetWavinfo and the fast path of ResampleSfx in id's client/snd_mem.c.
public import Quake2Foundation

/// A sound: one channel of samples, perhaps with a part that repeats (`sfxcache_t`).
///
/// ```swift
/// let sound = try WAVSound(bytes, name: "sound/weapons/blastf1a.wav")
/// let seconds = Double(sound.samples.count) / Double(sound.rate)
/// ```
public struct WAVSound: GameAsset, Hashable {
    /// The samples, in the size that the file has.
    public enum Samples: Sendable, Hashable {
        /// Samples from -128 to 127.
        case eightBit([Int8])

        /// Samples from -32,768 to 32,767.
        case sixteenBit([Int16])

        /// The number of samples.
        public var count: Int {
            switch self {
            case .eightBit(let samples): samples.count
            case .sixteenBit(let samples): samples.count
            }
        }
    }

    /// The number of samples for each second.
    public let rate: Int

    /// The samples.
    public let samples: Samples

    /// The sample at which the sound goes on after its end, or `nil` if it plays once.
    public let loopStart: Int?

    /// Decodes a sound.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if this isn't a sound of one channel with plain samples of 8 or 16 bits, if the
    ///   file ends too early (bug B-3.4), or if its loop could never end (bug B-3.7).
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        let chunks = try WAVChunks(bytes, name: name)
        var format = try chunks.required("fmt ")
        guard try format.readInteger(as: Int16.self) == 1 else { throw format.malformed("it is not plain PCM") }
        let channelCount = try format.readInteger(as: Int16.self)
        guard channelCount == 1 else { throw format.malformed("it has \(channelCount) channels and not one") }
        rate = Int(try format.readInteger(as: Int32.self))
        guard rate > 0 else { throw format.malformed("the rate is \(rate)") }
        // The bytes for each second and the bytes for each sample follow from the other numbers.
        _ = try format.readBytes(6)
        let bitCount = Int(try format.readInteger(as: Int16.self))
        guard bitCount == 8 || bitCount == 16 else { throw format.malformed("it has \(bitCount) bits a sample") }

        var data = try chunks.required("data")
        var count = data.remainingCount / (bitCount / 8)
        let loop = try chunks.loop()
        if let length = loop?.length, let start = loop?.start {
            guard start + length <= count else { throw data.malformed("the loop is longer than the sound") }
            count = start + length
        }
        guard count > 0, (0..<count).contains(loop?.start ?? 0) else {
            throw data.malformed("the loop starts at \(loop?.start ?? 0) of \(count) samples")
        }
        loopStart = loop?.start
        samples = try Self.samples(from: &data, count: count, bitCount: bitCount)
    }

    /// Reads the samples.
    ///
    /// - Parameters:
    ///   - data: A reader at the first sample.
    ///   - count: The number of samples.
    ///   - bitCount: The size of a sample, 8 or 16 bits.
    /// - Returns: The samples. Those of 8 bits have 128 for silence in the file.
    /// - Throws: `MalformedDataError` if the data ends first.
    private static func samples(
        from data: inout BinaryReader, count: Int, bitCount: Int
    ) throws(MalformedDataError) -> Samples {
        if bitCount == 8 {
            return .eightBit(try data.readBytes(count).map { Int8(truncatingIfNeeded: Int($0) - 128) })
        }
        let bytes = Array(try data.readBytes(count * 2))
        var samples: [Int16] = []
        samples.reserveCapacity(count)
        for start in stride(from: 0, to: bytes.count, by: 2) {
            samples.append(Int16(truncatingIfNeeded: UInt16(bytes[start]) | UInt16(bytes[start + 1]) << 8))
        }
        return .sixteenBit(samples)
    }
}
