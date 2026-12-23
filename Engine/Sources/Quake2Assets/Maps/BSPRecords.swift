// SPDX-License-Identifier: GPL-2.0-or-later
// dnode_t, dleaf_t, dmodel_t, dbrush_t, dbrushside_t, darea_t and dareaportal_t of id's qcommon/qfiles.h.
public import Quake2Foundation

/// A branch of a map's tree, which a plane cuts in two (`dnode_t`).
public struct BSPNode: Sendable, Hashable {
    /// What lies on one side of a node.
    public enum Child: Sendable, Hashable {
        /// Another node, by its position in ``BSPFile/nodes``.
        case node(Int)

        /// A leaf, by its position in ``BSPFile/leafs``.
        case leaf(Int)

        /// Creates a child from id's number: a node, or a leaf counted down from -1.
        ///
        /// - Parameter number: The number in the file.
        init(number: Int32) {
            self = number >= 0 ? .node(Int(number)) : .leaf(-1 - Int(number))
        }
    }

    /// The position of the plane in ``BSPFile/planes``.
    public let plane: Int

    /// What lies in front of the plane.
    public let front: Child

    /// What lies behind the plane.
    public let back: Child

    /// The corner of the node's box with the smallest coordinates.
    public let minimum: SIMD3<Int16>

    /// The corner of the node's box with the largest coordinates.
    public let maximum: SIMD3<Int16>

    /// The positions in ``BSPFile/faces`` of the faces that lie on the plane.
    public let faces: Range<Int>
}

/// A room or a part of one, in which everything has the same contents (`dleaf_t`).
public struct BSPLeaf: Sendable, Hashable {
    /// What fills the leaf.
    public let contents: Contents

    /// The group of leafs that see the same, or `nil` for a leaf that nothing sees from.
    public let cluster: Int?

    /// The area that the leaf lies in.
    public let area: Int

    /// The corner of the leaf's box with the smallest coordinates.
    public let minimum: SIMD3<Int16>

    /// The corner of the leaf's box with the largest coordinates.
    public let maximum: SIMD3<Int16>

    /// The positions in ``BSPFile/leafFaces`` of the leaf's faces.
    public let faces: Range<Int>

    /// The positions in ``BSPFile/leafBrushes`` of the leaf's brushes.
    public let brushes: Range<Int>
}

/// The map itself, or a part of it that moves by itself (`dmodel_t`).
public struct BSPModel: Sendable, Hashable {
    /// The corner of the model's box with the smallest coordinates.
    public let minimum: SIMD3<Float>

    /// The corner of the model's box with the largest coordinates.
    public let maximum: SIMD3<Float>

    /// The point that the model turns around, for sounds and lights.
    public let origin: SIMD3<Float>

    /// The top of the model's tree.
    ///
    /// A model of one brush can be a leaf.
    public let root: BSPNode.Child

    /// The positions in ``BSPFile/faces`` of the model's faces.
    public let faces: Range<Int>
}

/// A solid shape that things collide with (`dbrush_t`).
public struct BSPBrush: Sendable, Hashable {
    /// The positions in ``BSPFile/brushSides`` of the brush's sides.
    public let sides: Range<Int>

    /// What the brush is made of.
    public let contents: Contents
}

/// One side of a brush (`dbrushside_t`).
public struct BSPBrushSide: Sendable, Hashable {
    /// The position of the plane in ``BSPFile/planes``, which faces out of the brush.
    public let plane: Int

    /// The position in ``BSPFile/textures`` of the side's texture, or `nil` for a side without one (bug B-0.8).
    public let texture: Int?
}

/// A part of the map that closed doors can cut off (`darea_t`).
public struct BSPArea: Sendable, Hashable {
    /// The positions in ``BSPFile/areaPortals`` of the area's doors.
    public let portals: Range<Int>
}

/// A door from one area to another (`dareaportal_t`).
public struct BSPAreaPortal: Sendable, Hashable {
    /// The door's number, which both its sides share and the game opens it by.
    public let number: Int

    /// The area on the other side.
    public let otherArea: Int
}
