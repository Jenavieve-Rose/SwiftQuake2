// SPDX-License-Identifier: GPL-2.0-or-later
// FindChunk, FindNextChunk and GetWavinfo of id's client/snd_mem.c.
import Quake2Foundation

/// The parts of a WAV file, each with a name of four letters.
struct WAVChunks {
    /// A part of the file.
    private struct Chunk {
        /// The four letters.
        let name: String

        /// Where the part's contents start.
        let offset: Int

        /// The length of the contents in bytes, as the file gives it.
        let count: Int
    }

    /// The parts after the file's own header, in their order.
    private let chunks: [Chunk]

    /// A reader for the whole file.
    private let file: BinaryReader

    /// Splits a file.
    ///
    /// Only a part that is used has to lie within the file. As in id's code, a part of a wrong length at the end, or
    /// a few bytes left over, do no harm.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if this isn't a WAV file.
    init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        file = BinaryReader(bytes, file: name, section: "header")
        var reader = file
        guard try reader.readBytes(4).elementsEqual("RIFF".utf8), try reader.readBytes(4).count == 4,
            try reader.readBytes(4).elementsEqual("WAVE".utf8)
        else { throw file.malformed("it is not a WAV file") }
        var chunks: [Chunk] = []
        while reader.remainingCount >= 8 {
            let name = String(latin1: try reader.readBytes(4))
            let count = Int(try reader.readInteger(as: Int32.self))
            guard count >= 0 else { break }
            chunks.append(Chunk(name: name, offset: bytes.count - reader.remainingCount, count: count))
            // A byte fills up a part of odd length.
            _ = try reader.readBytes(min((count + 1) / 2 * 2, reader.remainingCount))
        }
        self.chunks = chunks
    }

    /// Returns the contents of a part.
    ///
    /// - Parameter chunk: The part.
    /// - Returns: A reader for the contents.
    /// - Throws: `MalformedDataError` if they don't lie within the file.
    private func contents(of chunk: Chunk) throws(MalformedDataError) -> BinaryReader {
        try file.subreader(at: chunk.offset, count: chunk.count, section: "chunk \(chunk.name)")
    }

    /// Returns a part that every sound has.
    ///
    /// - Parameter name: The part's name.
    /// - Returns: A reader for the first part with the name.
    /// - Throws: `MalformedDataError` if there is none, or if it doesn't lie within the file.
    func required(_ name: String) throws(MalformedDataError) -> BinaryReader {
        guard let chunk = chunks.first(where: { $0.name == name }) else {
            throw file.malformed("it has no chunk \(name)")
        }
        return try contents(of: chunk)
    }

    /// Returns the part of the sound that repeats.
    ///
    /// The start is the last number of the first cue point. If a `LIST` follows that holds a mark, in the way that
    /// the program Cool Edit wrote it, the mark gives the length.
    ///
    /// - Returns: The first sample and the number of samples, or `nil` if there is no cue point at all. The length is
    ///   `nil` for a loop that goes on to the sound's end.
    /// - Throws: `MalformedDataError` if the cue point or the list ends too early, or a number is negative.
    func loop() throws(MalformedDataError) -> (start: Int, length: Int?)? {
        guard let index = chunks.firstIndex(where: { $0.name == "cue " }) else { return nil }
        var cue = try contents(of: chunks[index])
        try cue.seek(to: 24)
        let start = Int(try cue.readInteger(as: Int32.self))
        guard start >= 0 else { throw cue.malformed("the loop starts at \(start)") }
        guard let chunk = chunks[index...].first(where: { $0.name == "LIST" }), chunk.count >= 24 else {
            return (start, nil)
        }
        var list = try contents(of: chunk)
        try list.seek(to: 16)
        let length = Int(try list.readInteger(as: Int32.self))
        guard try list.readBytes(4).elementsEqual("mark".utf8) else { return (start, nil) }
        guard length >= 0 else { throw list.malformed("the loop has \(length) samples") }
        // id's code takes a loop of no samples at the very start for one without a length.
        return (start, start + length == 0 ? nil : length)
    }
}
