// SPDX-License-Identifier: GPL-2.0-or-later
// The arguments of CM_BoxTrace and CM_TransformedBoxTrace of id's qcommon/cmodel.c.
public import Quake2Foundation

/// A box to sweep from one place to another.
///
/// ```swift
/// let shot = TraceQuery(from: muzzle, to: muzzle + forward * 8192, box: .point, mask: .shotMask)
/// ```
public struct TraceQuery: Sendable, Hashable {
    /// Where the box starts.
    public var start: SIMD3<Float>

    /// Where it is meant to go.
    ///
    /// A query that ends where it starts asks whether the box fits there.
    public var end: SIMD3<Float>

    /// The box, around the moving point.
    public var box: BoundingBox

    /// What stops it.
    public var mask: Contents

    /// Creates a query.
    ///
    /// - Parameters:
    ///   - start: Where the box starts.
    ///   - end: Where it is meant to go.
    ///   - box: The box, around the moving point.
    ///   - mask: What stops it.
    public init(from start: SIMD3<Float>, to end: SIMD3<Float>, box: BoundingBox, mask: Contents) {
        self.start = start
        self.end = end
        self.box = box
        self.mask = mask
    }
}

/// Something that a trace can hit: a part of the map, or a box (`headnode`).
public enum CollisionShape: Sendable, Hashable {
    /// A model of the map, by its number. The map itself is 0; doors and lifts follow.
    case model(Int)

    /// The box of a monster, a player or an item, around its own origin (`CM_HeadnodeForBox`).
    case box(BoundingBox)

    /// The map itself.
    public static let world = CollisionShape.model(0)
}

/// Where a shape is, and how it is turned.
public struct Placement: Sendable, Hashable {
    /// The place of the shape's own origin.
    public var origin: SIMD3<Float>

    /// Pitch, yaw and roll in degrees.
    ///
    /// A box is never turned.
    public var angles: SIMD3<Float>

    /// Creates a placement.
    ///
    /// - Parameters:
    ///   - origin: The place of the shape's own origin.
    ///   - angles: Pitch, yaw and roll in degrees.
    public init(origin: SIMD3<Float>, angles: SIMD3<Float> = .zero) {
        self.origin = origin
        self.angles = angles
    }

    /// Returns a point as the shape itself sees it.
    ///
    /// - Parameters:
    ///   - point: A point of the map.
    ///   - axes: The directions that the shape faces, or `nil` for one that isn't turned.
    /// - Returns: The point, measured from the shape's origin along its axes.
    func local(_ point: SIMD3<Float>, axes: AngleAxes?) -> SIMD3<Float> {
        let offset = point - origin
        guard let axes else { return offset }
        return SIMD3(offset.dot(axes.forward), -offset.dot(axes.right), offset.dot(axes.up))
    }
}
