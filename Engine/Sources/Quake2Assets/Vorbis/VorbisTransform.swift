// SPDX-License-Identifier: GPL-2.0-or-later
// Sections 1.3.2 and 4.3 of the Vorbis I specification of Xiph.Org.
import Foundation

/// Turns the spectra of one block size into sound (the inverse MDCT).
///
/// ```swift
/// let transform = VorbisTransform(blockSize: 2048)
/// let samples = transform.samples(of: spectrum)
/// ```
struct VorbisTransform: Sendable {
    /// The number of samples in a block, which is twice the number of values in a spectrum.
    let blockSize: Int

    /// The rising half of the window, for a neighbour of the same size or a larger one.
    let window: [Float]

    /// The factors for the values before and after the Fourier transform.
    private let twist: [SIMD2<Float>]

    /// The roots of one for the Fourier transform.
    private let roots: [SIMD2<Float>]

    /// The place of each value of the Fourier transform with its bits turned round.
    private let reversed: [Int]

    /// Prepares the tables.
    ///
    /// - Parameter blockSize: The number of samples in a block, a power of two from 64 to 8192.
    init(blockSize: Int) {
        self.blockSize = blockSize
        let half = blockSize / 2
        window = (0..<half).map { index in
            let slope = sin((Double(index) + 0.5) / Double(blockSize) * .pi)
            return Float(sin(.pi / 2 * slope * slope))
        }
        let count = half / 2
        twist = (0..<count).map { Self.root(of: Double(8 * $0 + 1) / Double(8 * half)) }
        roots = (0..<count / 2).map { Self.root(of: Double(2 * $0) / Double(count)) }
        let bitCount = count.trailingZeroBitCount
        reversed = (0..<count).map { index in
            (0..<bitCount).reduce(0) { $0 << 1 | index >> $1 & 1 }
        }
    }

    /// Returns a point on the unit circle.
    ///
    /// - Parameter angle: The angle in half turns, clockwise.
    /// - Returns: The point as a complex number.
    private static func root(of angle: Double) -> SIMD2<Float> {
        SIMD2(Float(cos(.pi * angle)), Float(-sin(.pi * angle)))
    }

    /// Multiplies two complex numbers.
    ///
    /// - Parameters:
    ///   - first: The first number.
    ///   - second: The second number.
    /// - Returns: The product.
    private static func multiply(_ first: SIMD2<Float>, _ second: SIMD2<Float>) -> SIMD2<Float> {
        SIMD2(first.x * second.x - first.y * second.y, first.x * second.y + first.y * second.x)
    }

    /// Transforms a spectrum.
    ///
    /// The block has mirror images in its two halves, so the work is a cosine transform of half its size, and that is a
    /// Fourier transform of a quarter.
    ///
    /// - Parameter spectrum: The values, half as many as the block has samples.
    /// - Returns: The samples of the block without a window.
    func samples(of spectrum: [Float]) -> [Float] {
        let half = blockSize / 2
        let quarter = half / 2
        var values = Array(repeating: SIMD2<Float>(), count: quarter)
        for index in 0..<quarter {
            let pair = SIMD2(spectrum[2 &* index], spectrum[half &- 1 &- 2 &* index])
            values[reversed[index]] = Self.multiply(pair, twist[index])
        }
        transform(&values)
        var cosines = Array(repeating: Float(0), count: half)
        for index in 0..<quarter {
            let value = Self.multiply(values[index], twist[index])
            cosines[2 &* index] = value.x
            cosines[half &- 1 &- 2 &* index] = -value.y
        }
        var samples = Array(repeating: Float(0), count: blockSize)
        for index in 0..<quarter {
            samples[index] = cosines[quarter &+ index]
            samples[half &- 1 &- index] = -cosines[quarter &+ index]
            samples[half &+ index] = -cosines[quarter &- 1 &- index]
            samples[blockSize &- 1 &- index] = -cosines[quarter &- 1 &- index]
        }
        return samples
    }

    /// Does a Fourier transform.
    ///
    /// - Parameter values: The values, in the order of ``reversed``. They are replaced by the result.
    private func transform(_ values: inout [SIMD2<Float>]) {
        let count = values.count
        var size = 1
        while size < count {
            let step = count / (2 * size)
            var start = 0
            while start < count {
                for index in 0..<size {
                    let first = values[start &+ index]
                    let second = Self.multiply(values[start &+ index &+ size], roots[index &* step])
                    values[start &+ index] = first + second
                    values[start &+ index &+ size] = first - second
                }
                start += 2 * size
            }
            size *= 2
        }
    }
}
