// SPDX-License-Identifier: GPL-2.0-or-later
// The vector functions of id's game/q_shared.c.

/// Vectors in id's order of evaluation. Each result is rounded where C rounds it, so it matches the reference bit
/// for bit; the functions of Apple's `simd` add in another order and can differ in the last bit.
extension SIMD3<Float> {
    /// Returns the sum of the products of the components (`DotProduct`).
    ///
    /// - Parameter other: The other vector.
    /// - Returns: The dot product, added from the first component to the last.
    public func dot(_ other: Self) -> Float {
        x * other.x + y * other.y + z * other.z
    }

    /// Returns a vector at right angles to this one and another (`CrossProduct`).
    ///
    /// - Parameter other: The other vector.
    /// - Returns: The cross product.
    public func cross(_ other: Self) -> Self {
        Self(y * other.z - z * other.y, z * other.x - x * other.z, x * other.y - y * other.x)
    }

    /// The vector's length (`VectorLength`).
    public var length: Float {
        // C takes the square root in double precision and then rounds it.
        Float(Double(dot(self)).squareRoot())
    }

    /// Gives the vector a length of 1, unless it is zero (`VectorNormalize`).
    ///
    /// - Returns: The length it had.
    @discardableResult
    public mutating func normalize() -> Float {
        let oldLength = length
        if oldLength != 0 {
            let inverse = 1 / oldLength
            self *= inverse
        }
        return oldLength
    }

    /// Returns a vector of length 1 at right angles to this one (`PerpendicularVector`).
    ///
    /// - Returns: The axis that is furthest from this vector, laid flat on the plane that it is the normal of.
    public func perpendicular() -> Self {
        var axis = 0
        var smallest: Float = 1
        for index in 0..<3 where abs(self[index]) < smallest {
            axis = index
            smallest = abs(self[index])
        }
        var result = Self.zero
        result[axis] = 1
        result = result.projected(onPlaneWithNormal: self)
        result.normalize()
        return result
    }

    /// Returns the point of a plane through the origin that is nearest to this point (`ProjectPointOnPlane`).
    ///
    /// - Parameter normal: The plane's normal, of any length but 0.
    /// - Returns: The point on the plane.
    public func projected(onPlaneWithNormal normal: Self) -> Self {
        let inverse = 1 / normal.dot(normal)
        let distance = normal.dot(self) * inverse
        let scaledNormal = normal * inverse
        return self - distance * scaledNormal
    }

    /// Returns the point turned around an axis through the origin (`RotatePointAroundVector`).
    ///
    /// - Parameters:
    ///   - axis: The axis, a vector of length 1.
    ///   - degrees: The angle.
    /// - Returns: The turned point.
    public func rotated(around axis: Self, byDegrees degrees: Float) -> Self {
        let right = axis.perpendicular()
        let up = right.cross(axis)
        let rows = RotationMatrix(
            Self(right.x, up.x, axis.x), Self(right.y, up.y, axis.y), Self(right.z, up.z, axis.z))
        let rotation = rows * RotationMatrix(aroundZByDegrees: degrees) * RotationMatrix(right, up, axis)
        return Self(rotation.rows.0.dot(self), rotation.rows.1.dot(self), rotation.rows.2.dot(self))
    }
}
