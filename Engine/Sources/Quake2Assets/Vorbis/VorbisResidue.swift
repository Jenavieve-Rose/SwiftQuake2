// SPDX-License-Identifier: GPL-2.0-or-later
// Section 8 of the Vorbis I specification of Xiph.Org.
import Quake2Foundation

/// The fine detail of a spectrum: vectors from codebooks, added up in as many as eight passes.
///
/// ```swift
/// let spectra = residue.spectra(from: &bits, isUsed: [true, true], count: 1024, books: books)
/// ```
struct VorbisResidue: Sendable {
    /// The number of passes.
    private static let passCount = 8

    /// How the values of a vector lie in the spectrum: 0 far apart, 1 side by side, 2 the same with all channels mixed.
    private let type: Int

    /// Where the detail starts and ends.
    private let range: Range<Int>

    /// The number of values that share a class.
    private let partSize: Int

    /// The number of classes.
    private let classCount: Int

    /// The codebook for the classes.
    private let classBook: Int

    /// The codebook of each pass for each class, class after class.
    private let passBooks: [Int?]

    /// Reads a residue from the setup header.
    ///
    /// - Parameters:
    ///   - reader: A reader at the residue.
    ///   - books: The codebooks.
    /// - Throws: `MalformedDataError` if the residue is damaged.
    init(_ reader: inout VorbisHeaderReader, books: [VorbisCodebook]) throws(MalformedDataError) {
        type = try reader.read(16)
        guard type <= 2 else { throw reader.malformed("there are no residues of type \(type)") }
        let start = try reader.read(24)
        let end = try reader.read(24)
        guard start <= end else { throw reader.malformed("a residue ends before its start") }
        range = start..<end
        partSize = try reader.read(24) + 1
        classCount = try reader.read(6) + 1
        classBook = try reader.readIndex(8, below: books.count, of: "codebook")
        var passes: [Int] = []
        for _ in 0..<classCount {
            let low = try reader.read(3)
            passes.append(try reader.readFlag() ? low | reader.read(5) << 3 : low)
        }
        var passBooks: [Int?] = []
        for bits in passes {
            for pass in 0..<Self.passCount {
                guard bits >> pass & 1 == 1 else {
                    passBooks.append(nil)
                    continue
                }
                let book = try reader.readIndex(8, below: books.count, of: "codebook")
                guard !books[book].vectors.isEmpty else {
                    throw reader.malformed("a residue uses a codebook without vectors")
                }
                passBooks.append(book)
            }
        }
        self.passBooks = passBooks
    }

    /// Reads the detail of some channels from a packet.
    ///
    /// - Parameters:
    ///   - bits: A reader at the detail.
    ///   - isUsed: For each channel, whether it has any.
    ///   - count: The number of values in a spectrum.
    ///   - books: The codebooks.
    /// - Returns: A spectrum for each channel. What the packet has no bits for is zero.
    func spectra(
        from bits: inout VorbisBitReader, isUsed: [Bool], count: Int, books: [VorbisCodebook]
    ) -> [[Float]] {
        let channelCount = isUsed.count
        guard type == 2 else {
            var spectra = isUsed.map { _ in Array(repeating: Float(0), count: count) }
            read(from: &bits, isUsed: isUsed, into: &spectra, books: books)
            return spectra
        }
        var mixed = [Array(repeating: Float(0), count: count * channelCount)]
        if isUsed.contains(true) { read(from: &bits, isUsed: [true], into: &mixed, books: books) }
        guard channelCount > 1 else { return mixed }
        return (0..<channelCount).map { channel in
            var spectrum = Array(repeating: Float(0), count: count)
            for index in 0..<count { spectrum[index] = mixed[0][index &* channelCount &+ channel] }
            return spectrum
        }
    }

    /// Reads all passes (section 8.6.2).
    ///
    /// - Parameters:
    ///   - bits: A reader at the detail.
    ///   - isUsed: For each spectrum, whether it has any.
    ///   - spectra: The spectra, which are zero.
    ///   - books: The codebooks.
    private func read(
        from bits: inout VorbisBitReader, isUsed: [Bool], into spectra: inout [[Float]], books: [VorbisCodebook]
    ) {
        let used = range.clamped(to: 0..<(spectra.first?.count ?? 0))
        let partCount = used.count / partSize
        let book = books[classBook]
        var classes = isUsed.map { _ in Array(repeating: 0, count: partCount + book.dimensions) }
        for pass in 0..<Self.passCount {
            for part in 0..<partCount {
                if pass == 0, part % book.dimensions == 0 {
                    // One code has the classes of several parts, the last one in the lowest place.
                    for channel in isUsed.indices where isUsed[channel] {
                        guard var entry = book.entry(from: &bits) else { return }
                        for index in (0..<book.dimensions).reversed() {
                            classes[channel][part + index] = entry % classCount
                            entry /= classCount
                        }
                    }
                }
                for channel in isUsed.indices where isUsed[channel] {
                    guard let index = passBooks[classes[channel][part] * Self.passCount + pass] else { continue }
                    let start = used.lowerBound + part * partSize
                    guard add(books[index], from: &bits, to: &spectra[channel], at: start) else { return }
                }
            }
        }
    }

    /// Adds the vectors of one part.
    ///
    /// - Parameters:
    ///   - book: The codebook.
    ///   - bits: A reader at the first vector.
    ///   - spectrum: The spectrum.
    ///   - start: Where the part starts.
    /// - Returns: `false` if the packet ended.
    private func add(
        _ book: VorbisCodebook, from bits: inout VorbisBitReader, to spectrum: inout [Float], at start: Int
    ) -> Bool {
        let dimensions = book.dimensions
        let stepCount = partSize / dimensions
        for step in 0..<stepCount {
            guard let entry = book.entry(from: &bits) else { return false }
            var source = entry &* dimensions
            var target = type == 0 ? start &+ step : start &+ step &* dimensions
            let stride = type == 0 ? stepCount : 1
            for _ in 0..<dimensions {
                spectrum[target] += book.vectors[source]
                source &+= 1
                target &+= stride
            }
        }
        return true
    }
}
