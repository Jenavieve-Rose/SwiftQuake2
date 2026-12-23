// SPDX-License-Identifier: GPL-2.0-or-later
// SCR_PlayCinematic and SCR_ReadNextFrame of id's client/cl_cin.c.
public import Quake2Foundation

/// A film: the introduction, or what comes between two units.
///
/// It holds the packed file and unpacks one frame each time it is asked.
///
/// ```swift
/// var film = try CINStream(bytes, name: "video/idlog.cin")
/// while let frame = try film.nextFrame() { show(frame) }
/// ```
public struct CINStream: Sendable {
    /// How the samples of a film's sound lie in a frame.
    public struct SoundFormat: Sendable, Hashable {
        /// The number of samples for each second.
        public let rate: Int

        /// The size of a sample in bytes, 1 or 2.
        public let sampleSize: Int

        /// The number of channels, 1 or 2.
        public let channelCount: Int
    }

    /// The number of frames for each second.
    public static let framesPerSecond = 14

    /// The highest rate of a film's sound. id's client had no room for more than 22,050 (bug B-3.12).
    public static let maximumSoundRate = 48_000

    /// The most bytes that a packed frame may have.
    private static let maximumPackedSize = 0x2_0000

    /// The width of the film in pixels.
    public let width: Int

    /// The height of the film in pixels.
    public let height: Int

    /// The format of the sound, or `nil` for a silent film.
    public let soundFormat: SoundFormat?

    /// The number of frames that have been read.
    public private(set) var frameCount = 0

    /// The tables that unpack the pixels.
    private let tables: HuffmanTables

    /// A reader at the next frame.
    private var reader: BinaryReader

    /// The colours, until a frame brings new ones.
    private var palette = Palette(rgb: [])

    /// A Boolean value that indicates whether the film is over.
    private var isFinished = false

    /// Starts a film.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if the picture or the sound has a size that the engine can't play (bug B-3.5),
    ///   or if the file ends before the first frame.
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        var reader = BinaryReader(bytes, file: name, section: "header")
        width = Int(try reader.readInteger(as: Int32.self))
        height = Int(try reader.readInteger(as: Int32.self))
        // Every pixel takes at least one bit of a packed frame.
        let maximumPixelCount = Self.maximumPackedSize * 8
        guard (1...maximumPixelCount).contains(width), (1...maximumPixelCount / width).contains(height) else {
            throw reader.malformed("\(width) by \(height) pixels are not the size of a film")
        }
        let rate = Int(try reader.readInteger(as: Int32.self))
        let sampleSize = Int(try reader.readInteger(as: Int32.self))
        let channelCount = Int(try reader.readInteger(as: Int32.self))
        // id's tool writes zeros for a film without a soundtrack.
        if rate == 0 {
            soundFormat = nil
        } else {
            guard (1...Self.maximumSoundRate).contains(rate), (1...2).contains(sampleSize),
                (1...2).contains(channelCount)
            else { throw reader.malformed("\(rate) samples a second of \(sampleSize) bytes can't be played") }
            soundFormat = SoundFormat(rate: rate, sampleSize: sampleSize, channelCount: channelCount)
        }
        tables = HuffmanTables(counts: Array(try reader.readBytes(HuffmanTables.byteCount)))
        self.reader = reader
    }

    /// Reads the next frame.
    ///
    /// - Returns: The frame, or `nil` at the end of the film.
    /// - Throws: `MalformedDataError` if the frame is damaged. The film is over then.
    public mutating func nextFrame() throws(MalformedDataError) -> CINFrame? {
        guard !isFinished else { return nil }
        // Only a frame that was read to its end lets the film go on.
        isFinished = true
        guard reader.remainingCount >= 4 else { return nil }
        let command = try reader.readInteger(as: Int32.self)
        // 2 ends the film, and 1 brings new colours.
        guard command != 2 else { return nil }
        if command == 1 { palette = Palette(rgb: try reader.readBytes(Palette.byteCount)) }
        let size = Int(try reader.readInteger(as: Int32.self))
        guard (4...Self.maximumPackedSize).contains(size) else {
            throw reader.malformed("a packed frame can't have \(size) bytes")
        }
        var packed = reader
        _ = try reader.readBytes(size)
        let count = Int(try packed.readInteger(as: Int32.self))
        guard count == width * height else {
            throw packed.malformed("frame \(frameCount) has \(count) pixels and not \(width * height)")
        }
        guard let pixels = tables.unpack(Array(try packed.readBytes(size - 4)), count: count) else {
            throw packed.malformed("frame \(frameCount) ends before its last pixel")
        }
        let sound = Array(try reader.readBytes(soundSize(of: frameCount)))
        defer { frameCount += 1 }
        isFinished = false
        return CINFrame(index: frameCount, pixels: pixels, palette: palette, sound: sound)
    }

    /// Returns the size of the sound in a frame.
    ///
    /// The rate isn't always a multiple of 14, so some frames have one sample more than others.
    ///
    /// - Parameter frame: The frame's number.
    /// - Returns: The size in bytes.
    private func soundSize(of frame: Int) -> Int {
        guard let format = soundFormat else { return 0 }
        let start = frame * format.rate / Self.framesPerSecond
        let end = (frame + 1) * format.rate / Self.framesPerSecond
        return (end - start) * format.sampleSize * format.channelCount
    }
}

/// One picture of a film, with the sound that goes with it.
public struct CINFrame: Sendable, Hashable {
    /// The frame's number, from 0.
    public let index: Int

    /// The palette index of each pixel, row by row from the top.
    public let pixels: [UInt8]

    /// The colours, which stay the same until a frame changes them.
    public let palette: Palette

    /// The sound for a fourteenth of a second, as the film's ``CINStream/soundFormat`` says.
    ///
    /// Samples of two bytes have the lower one first, and those of two channels alternate between left and right.
    public let sound: [UInt8]
}
