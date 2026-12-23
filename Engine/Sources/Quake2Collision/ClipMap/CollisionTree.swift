// SPDX-License-Identifier: GPL-2.0-or-later
// cnode_t, cbrushside_t, cbrush_t and cleaf_t of id's qcommon/cmodel.c, and CM_InitBoxHull.
import Quake2Assets
import Quake2Foundation

/// The planes, nodes, leafs and brushes that a trace goes through.
///
/// A map has one, and so has a single box, so that both are handled by the same code (`CM_InitBoxHull`).
struct CollisionTree: Sendable {
    /// A branch, which a plane cuts in two (`cnode_t`).
    struct Node: Sendable {
        /// The position of the plane.
        let plane: Int

        /// What lies in front of the plane: a node, or a leaf counted down from -1.
        let front: Int

        /// What lies behind the plane, in the same way.
        let back: Int
    }

    /// The end of a branch (`cleaf_t`).
    struct Leaf: Sendable {
        /// What fills the leaf.
        let contents: Contents

        /// The positions in ``leafBrushes`` of what lies in it.
        let brushes: Range<Int>
    }

    /// A solid shape (`cbrush_t`).
    struct Brush: Sendable {
        /// What it is made of.
        let contents: Contents

        /// The positions of its sides.
        let sides: Range<Int>
    }

    /// One side of a brush (`cbrushside_t`).
    struct Side: Sendable {
        /// The position of the plane, which faces out of the brush.
        let plane: Int

        /// The position in ``surfaces``.
        let surface: Int
    }

    /// The branches.
    let nodes: [Node]

    /// The planes of the branches and of the brushes.
    var planes: [Plane]

    /// The ends of the branches.
    let leafs: [Leaf]

    /// The positions of the brushes in each leaf.
    let leafBrushes: [UInt16]

    /// The solid shapes.
    let brushes: [Brush]

    /// The sides of the brushes.
    let sides: [Side]

    /// How the sides look and feel.
    ///
    /// The last is the one for a side that has no texture (bug B-0.8).
    let surfaces: [TraceSurface]

    /// Creates the tree of a map.
    ///
    /// - Parameter file: The map.
    init(_ file: BSPFile) {
        /// Returns id's number for a child of a node.
        ///
        /// - Parameter child: The child.
        /// - Returns: The number.
        func number(_ child: BSPNode.Child) -> Int {
            switch child {
            case .node(let index): index
            case .leaf(let index): -1 - index
            }
        }
        nodes = file.nodes.map { Node(plane: $0.plane, front: number($0.front), back: number($0.back)) }
        planes = file.planes
        leafs = file.leafs.map { Leaf(contents: $0.contents, brushes: $0.brushes) }
        leafBrushes = file.leafBrushes
        brushes = file.brushes.map { Brush(contents: $0.contents, sides: $0.sides) }
        let none = file.textures.count
        sides = file.brushSides.map { Side(plane: $0.plane, surface: $0.texture ?? none) }
        surfaces =
            file.textures.enumerated().map { TraceSurface(texture: $0, flags: $1.flags, value: $1.value) } + [.none]
    }

    /// Creates the tree of a box that ``setBox(_:)`` then gives a size (`CM_InitBoxHull`).
    ///
    /// Six nodes lie one behind the other. What is outside of one of the box's sides ends in the empty leaf 0, and
    /// what is left in leaf 1, which holds the box's only brush.
    init() {
        nodes = (0..<6).map { index in
            let next = index < 5 ? index + 1 : -2
            return Node(plane: index * 2, front: index % 2 == 0 ? -1 : next, back: index % 2 == 0 ? next : -1)
        }
        planes = Self.planes(of: .point)
        leafs = [Leaf(contents: [], brushes: 0..<0), Leaf(contents: .monster, brushes: 0..<1)]
        leafBrushes = [0]
        brushes = [Brush(contents: .monster, sides: 0..<6)]
        sides = (0..<6).map { Side(plane: $0 * 2 + $0 % 2, surface: 0) }
        surfaces = [.none]
    }

    /// Creates a tree without anything in it.
    ///
    /// - Parameter leafs: The leafs, which nothing leads to.
    init(leafs: [Leaf]) {
        nodes = []
        planes = []
        self.leafs = leafs
        leafBrushes = []
        brushes = []
        sides = []
        surfaces = [.none]
    }

    /// Gives the box another size (`CM_HeadnodeForBox`).
    ///
    /// - Parameter box: The size.
    mutating func setBox(_ box: BoundingBox) {
        for axis in 0..<3 {
            setPlanes(from: axis * 4, distance: box.maximum[axis])
            setPlanes(from: axis * 4 + 2, distance: box.minimum[axis])
        }
    }

    /// Moves the two planes of one of the box's sides.
    ///
    /// - Parameters:
    ///   - index: The position of the plane along the axis. The one against it follows.
    ///   - distance: The place on the axis.
    private mutating func setPlanes(from index: Int, distance: Float) {
        let along = planes[index]
        let against = planes[index + 1]
        planes[index] = Plane(normal: along.normal, distance: distance, kind: along.kind)
        planes[index + 1] = Plane(normal: against.normal, distance: -distance, kind: against.kind)
    }

    /// Returns the planes of a box: for each side one along the axis and one against it.
    ///
    /// - Parameter box: The box.
    /// - Returns: Twelve planes, for the largest and then the smallest x, y and z.
    private static func planes(of box: BoundingBox) -> [Plane] {
        (0..<12).map { index in
            let axis = index / 4
            var normal = SIMD3<Float>.zero
            normal[axis] = index % 2 == 0 ? 1 : -1
            let distance = index % 4 < 2 ? box.maximum[axis] : box.minimum[axis]
            // id gives those against the axis the kinds from 3 up, so that they are never tested as axial.
            let kind = Plane.Kind(rawValue: UInt8(index % 2 * 3 + axis)) ?? .nearX
            return Plane(normal: normal, distance: index % 2 == 0 ? distance : -distance, kind: kind)
        }
    }

    /// Returns the leaf that a point lies in (`CM_PointLeafnum_r`).
    ///
    /// - Parameters:
    ///   - point: The point.
    ///   - root: Where to start: a node, or a leaf counted down from -1.
    /// - Returns: The position of the leaf.
    func leaf(at point: SIMD3<Float>, below root: Int) -> Int {
        var number = root
        while number >= 0 {
            let node = nodes[number]
            let distance = planes[node.plane].offset(of: point)
            number = distance < 0 ? node.back : node.front
        }
        return -1 - number
    }
}

extension Plane {
    /// Returns how far a point lies in front of the plane.
    ///
    /// - Parameter point: The point.
    /// - Returns: The distance, below zero for a point behind the plane.
    func offset(of point: SIMD3<Float>) -> Float {
        if let axis = kind.axis { return point[axis] - distance }
        return normal.dot(point) - distance
    }
}
