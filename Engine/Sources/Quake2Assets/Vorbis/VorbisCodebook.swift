// SPDX-License-Identifier: GPL-2.0-or-later
// Section 3 of the Vorbis I specification of Xiph.Org.
import Quake2Foundation

/// A set of codes of different lengths, each for a number and perhaps for a vector (section 3).
///
/// ```swift
/// if let entry = codebook.entry(from: &bits) { use(codebook.vectors[entry * codebook.dimensions]) }
/// ```
struct VorbisCodebook: Sendable {
    /// The number of bits that a step of decoding looks at.
    private static let stepBits = 9

    /// The mark of a place that no code leads to.
    private static let nothing = -1

    /// The number of values in a vector, and of pixels that one classification stands for.
    let dimensions: Int

    /// The number of entries.
    let entryCount: Int

    /// The vectors of all entries one after the other, or nothing if the book only gives numbers.
    let vectors: [Float]

    /// Where the next nine bits lead to: an entry shifted by one, or a node with the lowest bit set.
    ///
    /// The number of bits it took lies from the 40th bit on. A place without a code is -1.
    private let steps: [Int]

    /// The two children of each node, in the same form without the number of bits.
    private let children: [Int]

    /// Reads a codebook from the setup header.
    ///
    /// - Parameter reader: A reader at the book.
    /// - Throws: `MalformedDataError` if the book is damaged.
    init(_ reader: inout VorbisHeaderReader) throws(MalformedDataError) {
        guard try reader.read(24) == 0x56_4342 else { throw reader.malformed("there is no codebook") }
        dimensions = try reader.read(16)
        entryCount = try reader.read(24)
        guard dimensions > 0, entryCount > 0 else { throw reader.malformed("a codebook is empty") }
        let lengths = try Self.lengths(from: &reader, count: entryCount)
        children = try Self.tree(of: lengths, reader)
        steps = Self.steps(in: children)
        vectors = try Self.vectors(from: &reader, count: entryCount, dimensions: dimensions)
    }

    /// Reads the lengths of the codes.
    ///
    /// - Parameters:
    ///   - reader: A reader at the lengths.
    ///   - count: The number of entries.
    /// - Returns: The length of each entry's code in bits, or 0 for an entry without one.
    /// - Throws: `MalformedDataError` if the header ends first or has too many lengths.
    private static func lengths(
        from reader: inout VorbisHeaderReader, count: Int
    ) throws(MalformedDataError) -> [Int] {
        try reader.reserveVectors(count)
        var lengths: [Int] = []
        if try reader.readFlag() {
            // The codes are in the order of their lengths, so only the number of each length is given.
            var length = try reader.read(5) + 1
            while lengths.count < count {
                let run = try reader.read(bitWidth(of: count - lengths.count))
                guard run <= count - lengths.count, length <= 32 else {
                    throw reader.malformed("a codebook has too many codes")
                }
                lengths.append(contentsOf: repeatElement(length, count: run))
                length += 1
            }
            return lengths
        }
        let isSparse = try reader.readFlag()
        guard count <= reader.remainingCount else { throw reader.malformed("a codebook has too many entries") }
        lengths.reserveCapacity(count)
        for _ in 0..<count {
            let isUsed = isSparse ? try reader.readFlag() : true
            lengths.append(isUsed ? try reader.read(5) + 1 : 0)
        }
        return lengths
    }

    /// Makes the tree of the codes (section 3.2.1): each entry in turn gets the lowest code that is still free.
    ///
    /// - Parameters:
    ///   - lengths: The lengths of the codes.
    ///   - reader: The reader, for errors.
    /// - Returns: The two children of each node.
    /// - Throws: `MalformedDataError` if there are more codes than there is room for, or if some room is left.
    private static func tree(
        of lengths: [Int], _ reader: VorbisHeaderReader
    ) throws(MalformedDataError) -> [Int] {
        // The next free code of each length, with the bits as they come first in the highest place. A zero means that
        // none is free but the very first one.
        var free = Array(repeating: UInt32(0), count: 33)
        var children = [nothing, nothing]
        var usedCount = 0
        for (entry, length) in lengths.enumerated() where length > 0 {
            var code: UInt32 = 0
            if usedCount == 0 {
                for depth in 1...length { free[depth] = 1 << UInt32(32 - depth) }
            } else {
                guard let depth = (1...length).last(where: { free[$0] != 0 }) else {
                    throw reader.malformed("a codebook has too many codes")
                }
                code = free[depth]
                free[depth] = 0
                if depth < length { for lower in depth + 1...length { free[lower] = code + 1 << UInt32(32 - lower) } }
            }
            usedCount += 1
            insert(entry, code: code, length: length, into: &children)
        }
        // The code of a book's only entry is one bit, whose value doesn't matter.
        if usedCount == 1, children.count == 2 {
            children[1] = children[0]
        } else if !free.allSatisfy({ $0 == 0 }) {
            throw reader.malformed("a codebook has too few codes")
        }
        return children
    }

    /// Puts an entry into the tree.
    ///
    /// - Parameters:
    ///   - entry: The entry.
    ///   - code: Its code, whose first bit is the highest of 32.
    ///   - length: The number of bits in the code.
    ///   - children: The two children of each node.
    private static func insert(_ entry: Int, code: UInt32, length: Int, into children: inout [Int]) {
        var node = 0
        for depth in 1..<length + 1 {
            let place = node * 2 + Int(code >> UInt32(32 - depth) & 1)
            if depth == length {
                children[place] = entry << 1
            } else if children[place] == nothing {
                node = children.count / 2
                children[place] = node << 1 | 1
                children.append(contentsOf: [nothing, nothing])
            } else {
                node = children[place] >> 1
            }
        }
    }

    /// Follows every pattern of nine bits as far as it goes.
    ///
    /// - Parameter children: The two children of each node.
    /// - Returns: Where the patterns lead to.
    private static func steps(in children: [Int]) -> [Int] {
        (0..<1 << stepBits).map { bits in
            var place = 1
            var length = 0
            while place & 1 == 1, place != nothing, length < stepBits {
                place = children[(place >> 1) * 2 + (bits >> length & 1)]
                length += 1
            }
            return place == nothing ? nothing : place | length << 40
        }
    }

    /// Reads the vectors.
    ///
    /// - Parameters:
    ///   - reader: A reader at the kind of vectors.
    ///   - count: The number of entries.
    ///   - dimensions: The number of values in a vector.
    /// - Returns: The vectors, or nothing if the book has none.
    /// - Throws: `MalformedDataError` if the kind is unknown or there are too many vectors.
    private static func vectors(
        from reader: inout VorbisHeaderReader, count: Int, dimensions: Int
    ) throws(MalformedDataError) -> [Float] {
        let kind = try reader.read(4)
        guard kind > 0 else { return [] }
        guard kind <= 2 else { throw reader.malformed("there are no codebooks of type \(kind)") }
        let minimum = float(try reader.read(32))
        let step = float(try reader.read(32))
        let valueBits = try reader.read(4) + 1
        let isSequence = try reader.readFlag()
        try reader.reserveVectors(count * dimensions)
        // Type 1 has a few values, and an entry's number says which of them stand in its vector.
        let valueCount = kind == 1 ? root(dimensions, of: count) : count * dimensions
        guard valueCount * valueBits <= reader.remainingCount else {
            throw reader.malformed("a codebook has too many values")
        }
        var values: [Float] = []
        for _ in 0..<valueCount { values.append(Float(try reader.read(valueBits)) * step + minimum) }
        var vectors: [Float] = []
        vectors.reserveCapacity(count * dimensions)
        for entry in 0..<count {
            var last: Float = 0
            var rest = entry
            for dimension in 0..<dimensions {
                let index = kind == 1 ? rest % valueCount : entry * dimensions + dimension
                rest /= valueCount
                vectors.append(values[index] + last)
                if isSequence { last = vectors[vectors.count - 1] }
            }
        }
        return vectors
    }

    /// Returns the largest number whose power isn't above another number (`lookup1_values`).
    ///
    /// - Parameters:
    ///   - exponent: The exponent.
    ///   - limit: The other number.
    /// - Returns: The number, which is at least 1.
    private static func root(_ exponent: Int, of limit: Int) -> Int {
        var root = 1
        while true {
            var power = 1
            for _ in 0..<exponent where power <= limit { power *= root + 1 }
            if power > limit { return root }
            root += 1
        }
    }

    /// Returns the number that a header's 32 bits stand for (`float32_unpack`).
    ///
    /// - Parameter bits: The bits: 21 for the value, 10 for the power of two, and the sign.
    /// - Returns: The number.
    private static func float(_ bits: Int) -> Float {
        let magnitude = Double(sign: .plus, exponent: (bits >> 21 & 0x3FF) - 788, significand: 1)
        return Float(Double(bits & 0x1F_FFFF) * magnitude * (bits >> 31 & 1 == 1 ? -1 : 1))
    }

    /// Returns how many bits a number takes (`ilog`).
    ///
    /// - Parameter value: The number, which isn't negative.
    /// - Returns: The number of bits, which is 0 for 0.
    static func bitWidth(of value: Int) -> Int {
        Int.bitWidth - value.leadingZeroBitCount
    }

    /// Reads an entry's code.
    ///
    /// - Parameter bits: A reader at the code.
    /// - Returns: The entry, or `nil` at the end of the packet.
    func entry(from bits: inout VorbisBitReader) -> Int? {
        let step = steps[bits.peek(Self.stepBits)]
        guard step != Self.nothing, bits.skip(step >> 40) else { return nil }
        var place = step & 0xFF_FFFF_FFFF
        while place & 1 == 1 {
            guard let bit = bits.read(1) else { return nil }
            place = children[(place >> 1) * 2 + bit]
        }
        return place == Self.nothing ? nil : place >> 1
    }
}
