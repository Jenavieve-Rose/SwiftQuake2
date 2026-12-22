// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation

/// Three rows of three numbers, as id's `float m[3][3]`.
///
/// ```swift
/// let turn = RotationMatrix(aroundZByDegrees: 90)
/// let twice = turn * turn
/// ```
struct RotationMatrix {
    /// The rows from the top down.
    let rows: (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)

    /// Creates a matrix from its rows.
    ///
    /// - Parameters:
    ///   - first: The top row.
    ///   - second: The middle row.
    ///   - third: The bottom row.
    init(_ first: SIMD3<Float>, _ second: SIMD3<Float>, _ third: SIMD3<Float>) {
        rows = (first, second, third)
    }

    /// Creates the rotation about the z axis that `RotatePointAroundVector` uses.
    ///
    /// - Parameter degrees: The angle.
    init(aroundZByDegrees degrees: Float) {
        // C works out the angle, its sine and its cosine in double precision.
        let angle = Double(degrees) * Double.pi / 180
        let cosine = Float(cos(angle))
        let sine = Float(sin(angle))
        self.init(SIMD3(cosine, sine, 0), SIMD3(-sine, cosine, 0), SIMD3(0, 0, 1))
    }

    /// Returns the product of two matrices, with id's order of additions (`R_ConcatRotations`).
    ///
    /// - Parameters:
    ///   - left: The matrix whose rows are combined.
    ///   - right: The matrix that supplies the rows.
    /// - Returns: The product.
    static func * (left: Self, right: Self) -> Self {
        /// Returns one row of the product.
        ///
        /// - Parameter row: The row of the left matrix.
        /// - Returns: The row of the product.
        func combine(_ row: SIMD3<Float>) -> SIMD3<Float> {
            row.x * right.rows.0 + row.y * right.rows.1 + row.z * right.rows.2
        }
        return Self(combine(left.rows.0), combine(left.rows.1), combine(left.rows.2))
    }
}
