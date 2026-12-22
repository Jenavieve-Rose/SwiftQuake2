// SPDX-License-Identifier: GPL-2.0-or-later
// cplane_t of id's game/q_shared.h, and BoxOnPlaneSide of q_shared.c.

/// A plane that cuts space in two, with what makes tests against it fast (`cplane_t`).
///
/// ```swift
/// let floor = Plane(normal: SIMD3(0, 0, 1), distance: 24, kind: .z)
/// floor.side(ofBoxFrom: SIMD3(0, 0, 0), to: SIMD3(16, 16, 56))  // .both
/// ```
public struct Plane: Sendable, Hashable {
    /// How a plane lies, with id's numbers (`PLANE_X` and so on).
    public enum Kind: UInt8, Sendable {
        /// At right angles to the x axis.
        case x = 0

        /// At right angles to the y axis.
        case y = 1

        /// At right angles to the z axis.
        case z = 2

        /// At an angle, with x as the normal's largest component.
        case nearX = 3

        /// At an angle, with y as the normal's largest component.
        case nearY = 4

        /// At an angle, with z as the normal's largest component.
        case nearZ = 5

        /// The number of the axis that the plane is at right angles to, or `nil` if it lies at an angle.
        public var axis: Int? {
            rawValue < 3 ? Int(rawValue) : nil
        }
    }

    /// The sides of a plane that something lies on.
    public struct Side: OptionSet, Sendable, Hashable {
        /// The sides as id's bits.
        public let rawValue: UInt8

        /// Creates a set from id's bits.
        ///
        /// - Parameter rawValue: 1 for the front, 2 for the back and 3 for both.
        public init(rawValue: UInt8) {
            self.rawValue = rawValue
        }

        /// The side that the normal points to.
        public static let front = Side(rawValue: 1)

        /// The side that the normal points away from.
        public static let back = Side(rawValue: 2)

        /// Both sides, for something that the plane cuts.
        public static let both: Side = [.front, .back]
    }

    /// The direction at right angles to the plane, of length 1.
    public let normal: SIMD3<Float>

    /// The distance from the origin to the plane along the normal.
    public let distance: Float

    /// How the plane lies.
    public let kind: Kind

    /// The components of the normal that are below zero, as bits: 1 for x, 2 for y and 4 for z (`signbits`).
    public let signBits: UInt8

    /// Creates a plane and works out its sign bits.
    ///
    /// - Parameters:
    ///   - normal: The direction at right angles to the plane, of length 1.
    ///   - distance: The distance from the origin along the normal.
    ///   - kind: How the plane lies. For an axial plane the normal must point along the axis, not against it.
    public init(normal: SIMD3<Float>, distance: Float, kind: Kind) {
        self.normal = normal
        self.distance = distance
        self.kind = kind
        signBits = (normal.x < 0 ? 1 : 0) | (normal.y < 0 ? 2 : 0) | (normal.z < 0 ? 4 : 0)
    }

    /// Returns the sides of the plane that a box lies on (`BoxOnPlaneSide`).
    ///
    /// - Parameters:
    ///   - minimum: The corner of the box with the smallest coordinates.
    ///   - maximum: The corner with the largest.
    /// - Returns: The front, the back or both. A box that only touches an axial plane isn't cut by it.
    public func side(ofBoxFrom minimum: SIMD3<Float>, to maximum: SIMD3<Float>) -> Side {
        if let axis = kind.axis {
            if distance <= minimum[axis] { return .front }
            if distance >= maximum[axis] { return .back }
            return .both
        }
        // The corners that lie furthest along the normal and furthest against it.
        let isNegative = SIMD3<Int32>(truncatingIfNeeded: SIMD3(signBits & 1, signBits & 2, signBits & 4)) .!= 0
        let ahead = maximum.replacing(with: minimum, where: isNegative)
        let behind = minimum.replacing(with: maximum, where: isNegative)
        var sides: Side = []
        if normal.dot(ahead) >= distance { sides.insert(.front) }
        if normal.dot(behind) < distance { sides.insert(.back) }
        return sides
    }
}
