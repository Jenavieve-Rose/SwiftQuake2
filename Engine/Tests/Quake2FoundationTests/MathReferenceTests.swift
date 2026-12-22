// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2TestSupport
import Testing

/// The inputs that `Reference/headless/math_verb.c` made, from the same generator.
private struct MathInputs {
    /// The numbers of one function.
    private var generator: SeededGenerator

    /// Creates the inputs of a function.
    ///
    /// - Parameter function: The function's position in `math_verb.c`, which is the seed.
    init(function: UInt64) {
        generator = SeededGenerator(seed: function)
    }

    /// Returns the next number between the range's negative and the range.
    ///
    /// - Parameter range: The largest number.
    /// - Returns: The number.
    mutating func number(_ range: Float) -> Float {
        Float(Double(generator.next() >> 11) * 0x1p-53 * 2 * Double(range) - Double(range))
    }

    /// Returns a vector of three numbers between the range's negative and the range.
    ///
    /// - Parameter range: The largest number.
    /// - Returns: The vector.
    mutating func vector(_ range: Float) -> SIMD3<Float> {
        let first = number(range)
        let second = number(range)
        return SIMD3(first, second, number(range))
    }

    /// Returns a plane, which is axial for every fourth input.
    ///
    /// - Parameter index: The input's position.
    /// - Returns: The plane.
    mutating func plane(_ index: Int) -> Plane {
        var normal = vector(1)
        normal.normalize()
        var kind = Plane.Kind.nearX
        if index.isMultiple(of: 4) {
            let axis = index / 4 % 3
            normal = .zero
            normal[axis] = 1
            kind = [.x, .y, .z][axis]
        }
        return Plane(normal: normal, distance: number(200), kind: kind)
    }
}

@Suite("Math against the reference")
struct MathReferenceTests {
    /// Compares 1,000 results of a function with the reference's, bit for bit.
    ///
    /// - Parameters:
    ///   - name: The function's name in the capture.
    ///   - function: Its position in `math_verb.c`.
    ///   - result: Makes the inputs and returns the result, as the capture writes it.
    /// - Throws: An error if the capture can't be read.
    private func compare(
        _ name: String, _ function: UInt64, result: (inout MathInputs, Int) -> String
    ) throws {
        let expected = try Fixture(named: "reference-math.tsv").rows.filter { $0[0] == name }.map { $0[2] }
        #expect(expected.count == 1000)
        var inputs = MathInputs(function: function)
        for (index, reference) in expected.enumerated() {
            let port = result(&inputs, index)
            guard port == reference else {
                Issue.record("\(name) \(index): the port gives \(port), the reference \(reference)")
                return
            }
        }
    }

    /// Returns the bits of some numbers, as the capture writes them.
    ///
    /// - Parameter values: The numbers.
    /// - Returns: Eight hexadecimal digits for each.
    private func bits(_ values: Float...) -> String {
        values.map { value in
            let digits = String(value.bitPattern, radix: 16)
            return String(repeating: "0", count: 8 - digits.count) + digits
        }.joined(separator: " ")
    }

    /// Returns the bits of a vector's components.
    ///
    /// - Parameter vector: The vector.
    /// - Returns: Eight hexadecimal digits for each component.
    private func bits(_ vector: SIMD3<Float>) -> String {
        bits(vector.x, vector.y, vector.z)
    }

    @Test("T1.5: the axes of 1,000 angles", .tags(.parity))
    func axes() throws {
        try compare("angle vectors", 0) { inputs, _ in
            let axes = AngleAxes(angles: inputs.vector(720))
            return [bits(axes.forward), bits(axes.right), bits(axes.up)].joined(separator: " ")
        }
    }

    @Test("T1.5: 1,000 normalized vectors, the first of them zero", .tags(.parity))
    func normalize() throws {
        try compare("normalize", 1) { inputs, index in
            var vector = inputs.vector(4096)
            if index == 0 { vector = .zero }
            let length = vector.normalize()
            return bits(vector) + " " + bits(length)
        }
    }

    @Test("T1.5: 1,000 perpendicular vectors", .tags(.parity))
    func perpendicular() throws {
        try compare("perpendicular", 2) { inputs, _ in
            var vector = inputs.vector(1)
            vector.normalize()
            return bits(vector.perpendicular())
        }
    }

    @Test("T1.5: 1,000 rotated points", .tags(.parity))
    func rotated() throws {
        try compare("rotate point", 3) { inputs, _ in
            var axis = inputs.vector(1)
            axis.normalize()
            let point = inputs.vector(512)
            return bits(point.rotated(around: axis, byDegrees: inputs.number(720)))
        }
    }

    @Test("T1.5: the side of a plane for 1,000 boxes", .tags(.parity))
    func boxSide() throws {
        try compare("box side", 4) { inputs, index in
            let plane = inputs.plane(index)
            let minimum = inputs.vector(128)
            var maximum = inputs.vector(64)
            for axis in 0..<3 { maximum[axis] += minimum[axis] + 64 }
            return String(plane.side(ofBoxFrom: minimum, to: maximum).rawValue)
        }
    }

    @Test("T1.5: 1,000 angles between two others", .tags(.parity))
    func interpolate() throws {
        try compare("lerp angle", 5) { inputs, _ in
            let vector = inputs.vector(360)
            return bits(Angle.interpolated(from: vector.x, to: vector.y, fraction: (vector.z + 360) / 720))
        }
    }

    @Test("T1.5: 1,000 angles brought into one turn", .tags(.parity))
    func wrap() throws {
        try compare("angle modulo", 6) { inputs, _ in bits(Angle.wrapped(inputs.number(3600))) }
        #expect(Angle.wrapped(.infinity) == 0)
        #expect(Angle.wrapped(.nan) == 0)
    }

    @Test("T1.5: the 162 directions that a byte can name", .tags(.parity))
    func byteDirections() throws {
        let rows = try Fixture(named: "reference-math.tsv").rows.filter { $0[0] == "byte direction" }
        #expect(rows.map { $0[2] } == ByteDirections.vectors.indices.map { bits(ByteDirections.vectors[$0]) })
        #expect(rows.count == 162)
    }
}
