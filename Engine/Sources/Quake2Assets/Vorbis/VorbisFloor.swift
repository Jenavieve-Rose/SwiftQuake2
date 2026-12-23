// SPDX-License-Identifier: GPL-2.0-or-later
// Section 7 of the Vorbis I specification of Xiph.Org.
import Quake2Foundation

/// The rough shape of a spectrum: lines between points, on a scale of decibels (floor type 1).
///
/// ```swift
/// if let heights = floor.heights(from: &bits, books: books) { floor.apply(heights, to: &spectrum, count: 1024) }
/// ```
struct VorbisFloor: Sendable {
    /// Points that are packed in the same way.
    private struct PointClass {
        /// The number of points.
        let count: Int

        /// The number of bits that choose the codebook of a point.
        let choiceBits: Int

        /// The codebook for the choices, if there is more than one.
        let choiceBook: Int?

        /// The codebooks to choose from.
        ///
        /// A point without one lies on the line between its neighbours.
        let books: [Int?]
    }

    /// The most points that a floor may have.
    private static let maximumPointCount = 65

    /// The 256 strengths, from -140 decibels up to 1.
    ///
    /// Each is 10^(7/256) times the one before (`floor1_inverse_dB_table`).
    private static let strengths: [Float] = {
        var strengths: [Float] = []
        var strength = 1e-7
        for _ in 0..<256 {
            strength *= 1.064985635350429
            strengths.append(Float(strength))
        }
        return strengths
    }()

    /// The classes of the points after the first two, group by group.
    private let groups: [PointClass]

    /// The height of a step.
    private let multiplier: Int

    /// The places of the points in the spectrum.
    private let places: [Int]

    /// The points from left to right.
    private let order: [Int]

    /// For each point from the third on, the nearest ones before it in the list to its left and right.
    private let neighbors: [(left: Int, right: Int)]

    /// Reads a floor from the setup header.
    ///
    /// - Parameters:
    ///   - reader: A reader at the floor.
    ///   - bookCount: The number of codebooks.
    /// - Throws: `MalformedDataError` if the floor is damaged, or of type 0, which no encoder has made since 2001.
    init(_ reader: inout VorbisHeaderReader, bookCount: Int) throws(MalformedDataError) {
        let type = try reader.read(16)
        guard type == 1 else { throw reader.malformed("floors of type \(type) are not supported") }
        var groupClasses: [Int] = []
        for _ in 0..<(try reader.read(5)) { groupClasses.append(try reader.read(4)) }
        var classes: [PointClass] = []
        for _ in 0..<(groupClasses.max() ?? -1) + 1 {
            classes.append(try Self.pointClass(from: &reader, bookCount: bookCount))
        }
        groups = groupClasses.map { classes[$0] }
        multiplier = try reader.read(2) + 1
        let placeBits = try reader.read(4)
        var places = [0, 1 << placeBits]
        for group in groups {
            for _ in 0..<group.count { places.append(try reader.read(placeBits)) }
        }
        guard places.count <= Self.maximumPointCount, Set(places).count == places.count else {
            throw reader.malformed("a floor has too many points or two at one place")
        }
        self.places = places
        order = places.indices.sorted { places[$0] < places[$1] }
        neighbors = places.indices.map { index in
            let earlier = places.indices.prefix(index)
            let left = earlier.filter { places[$0] < places[index] }.max { places[$0] < places[$1] }
            let right = earlier.filter { places[$0] > places[index] }.min { places[$0] < places[$1] }
            return (left ?? 0, right ?? 1)
        }
    }

    /// Reads how some points are packed.
    ///
    /// - Parameters:
    ///   - reader: A reader at the class.
    ///   - bookCount: The number of codebooks.
    /// - Returns: The class.
    /// - Throws: `MalformedDataError` if a codebook isn't there.
    private static func pointClass(
        from reader: inout VorbisHeaderReader, bookCount: Int
    ) throws(MalformedDataError) -> PointClass {
        let count = try reader.read(3) + 1
        let choiceBits = try reader.read(2)
        let choiceBook = choiceBits > 0 ? try reader.readIndex(8, below: bookCount, of: "codebook") : nil
        var books: [Int?] = []
        for _ in 0..<1 << choiceBits {
            let book = try reader.readIndex(8, below: bookCount + 1, of: "codebook")
            books.append(book == 0 ? nil : book - 1)
        }
        return PointClass(count: count, choiceBits: choiceBits, choiceBook: choiceBook, books: books)
    }

    /// Reads the heights of the points from a packet (section 7.2.3).
    ///
    /// - Parameters:
    ///   - bits: A reader at the floor.
    ///   - books: The codebooks.
    /// - Returns: The height of each point in steps, or `nil` for one that lies on the line between its neighbours. The
    ///   whole result is `nil` if the channel is silent or the packet ends too early.
    func heights(from bits: inout VorbisBitReader, books: [VorbisCodebook]) -> [Int?]? {
        guard bits.read(1) == 1 else { return nil }
        let range = [256, 128, 86, 64][multiplier - 1]
        let heightBits = VorbisCodebook.bitWidth(of: range - 1)
        guard let first = bits.read(heightBits), let last = bits.read(heightBits) else { return nil }
        var values = [first, last]
        for group in groups {
            var choices = 0
            if let book = group.choiceBook {
                guard let entry = books[book].entry(from: &bits) else { return nil }
                choices = entry
            }
            for _ in 0..<group.count {
                let book = group.books[choices & (1 << group.choiceBits - 1)]
                choices >>= group.choiceBits
                guard let book else {
                    values.append(0)
                    continue
                }
                guard let value = books[book].entry(from: &bits) else { return nil }
                values.append(value)
            }
        }
        return unfold(values, range: range)
    }

    /// Turns the differences from the lines into heights (section 7.2.4, step 1).
    ///
    /// - Parameters:
    ///   - values: The heights of the first two points, and the differences of the others.
    ///   - range: The number of steps on the scale.
    /// - Returns: The heights, or `nil` for a point on the line between its neighbours.
    private func unfold(_ values: [Int], range: Int) -> [Int?] {
        var heights = values
        var isUsed = Array(repeating: true, count: values.count)
        for index in 2..<max(values.count, 2) {
            let (left, right) = neighbors[index]
            let middle = Self.height(
                at: places[index], from: (places[left], heights[left]), to: (places[right], heights[right]))
            let value = values[index]
            guard value != 0 else {
                heights[index] = middle
                isUsed[index] = false
                continue
            }
            isUsed[left] = true
            isUsed[right] = true
            let (above, below) = (range - middle, middle)
            if value >= min(above, below) * 2 {
                heights[index] = above > below ? value - below + middle : middle - value + above - 1
            } else {
                heights[index] = value & 1 == 1 ? middle - (value + 1) / 2 : middle + value / 2
            }
            // Only a damaged packet leaves the scale.
            heights[index] = min(max(heights[index], 0), range - 1)
        }
        return zip(heights, isUsed).map { $1 ? $0 : nil }
    }

    /// Returns the height of a line at a place between its ends (`render_point`).
    ///
    /// - Parameters:
    ///   - place: The place.
    ///   - start: The place and the height of the left end.
    ///   - end: The place and the height of the right end.
    /// - Returns: The height, rounded towards that of the left end.
    private static func height(at place: Int, from start: (Int, Int), to end: (Int, Int)) -> Int {
        let rise = end.1 - start.1
        let offset = rise.magnitude * UInt(place - start.0) / UInt(end.0 - start.0)
        return rise < 0 ? start.1 - Int(offset) : start.1 + Int(offset)
    }

    /// Multiplies a spectrum with the floor (section 7.2.4, step 2).
    ///
    /// - Parameters:
    ///   - heights: The heights of the points.
    ///   - spectrum: The spectrum.
    ///   - count: The number of values in the spectrum.
    func apply(_ heights: [Int?], to spectrum: inout [Float], count: Int) {
        let strengths = Self.strengths
        var place = 0
        var height = (heights[0] ?? 0) * multiplier
        for point in order.dropFirst() {
            guard let next = heights[point] else { continue }
            let end = (places[point], next * multiplier)
            Self.applyLine(from: (place, height), to: end, strengths, to: &spectrum, count: count)
            (place, height) = end
        }
        for index in min(place, count)..<count { spectrum[index] *= strengths[min(max(height, 0), 255)] }
    }

    /// Multiplies a part of a spectrum with a line (`render_line`).
    ///
    /// - Parameters:
    ///   - start: The place and the height of the left end.
    ///   - end: The place and the height of the right end, which isn't part of the line.
    ///   - strengths: The strength of each height.
    ///   - spectrum: The spectrum.
    ///   - count: The number of values in the spectrum.
    private static func applyLine(
        from start: (Int, Int), to end: (Int, Int), _ strengths: [Float], to spectrum: inout [Float], count: Int
    ) {
        let width = end.0 - start.0
        let rise = end.1 - start.1
        let base = rise / width
        let rest = Int(rise.magnitude) - abs(base) * width
        let direction = rise < 0 ? -1 : 1
        var height = start.1
        var error = 0
        var index = start.0
        while index < min(end.0, count) {
            spectrum[index] *= strengths[min(max(height, 0), 255)]
            height += base
            error += rest
            if error >= width {
                error -= width
                height += direction
            }
            index += 1
        }
    }
}
