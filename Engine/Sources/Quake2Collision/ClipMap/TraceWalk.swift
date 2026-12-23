// SPDX-License-Identifier: GPL-2.0-or-later
// CM_BoxTrace, CM_RecursiveHullCheck, CM_TraceToLeaf and CM_ClipBoxToBrush of id's qcommon/cmodel.c.
import Quake2Foundation

/// One trace through one tree (`CM_BoxTrace`).
///
/// Every number is worked out in the order and the precision that C gives it, so the results are the reference's bit
/// for bit. Where id's code calls itself for the two sides of a plane, the far side waits in the workspace instead,
/// so that no map can use up the stack (bug B-4.2).
///
/// ```swift
/// var walk = TraceWalk(query)
/// walk.run(through: tree, below: 0, using: &workspace)
/// return walk.result
/// ```
struct TraceWalk {
    /// How far in front of a surface a trace stops, so that rounding never puts it behind (`DIST_EPSILON`).
    private static let distanceEpsilon = 0.03125

    /// What to trace.
    let query: TraceQuery

    /// Whether the box has no size (`trace_ispoint`).
    private let isPoint: Bool

    /// How far the box reaches from its origin along each axis (`trace_extents`).
    private let extents: SIMD3<Float>

    /// What has been hit so far.
    var result: TraceResult

    /// Prepares a trace.
    ///
    /// - Parameter query: What to trace.
    init(_ query: TraceQuery) {
        self.query = query
        isPoint = query.box.minimum == .zero && query.box.maximum == .zero
        let below = -query.box.minimum
        extents = isPoint ? .zero : query.box.maximum.replacing(with: below, where: below .> query.box.maximum)
        result = TraceResult(reaching: query.end)
    }

    /// Runs the trace.
    ///
    /// - Parameters:
    ///   - tree: The tree.
    ///   - root: Where to start: a node, or a leaf counted down from -1.
    ///   - workspace: What the trace may write to. Its box may be the tree.
    mutating func run(through tree: CollisionTree, below root: Int, using workspace: inout TraceWorkspace) {
        guard !tree.nodes.isEmpty else { return }
        workspace.marks.begin(brushCount: tree.brushes.count)
        if query.start == query.end {
            testPosition(in: tree, below: root, using: &workspace)
            return
        }
        sweep(through: tree, below: root, using: &workspace)
        if result.fraction != 1 {
            result.end = query.start + result.fraction * (query.end - query.start)
        }
    }

    /// Returns how far from the origin the moving point touches a plane with the box around it.
    ///
    /// - Parameter plane: The plane.
    /// - Returns: The distance of the plane, pushed out by the box.
    func distance(to plane: Plane) -> Float {
        let corner = query.box.minimum.replacing(with: query.box.maximum, where: plane.normal .< 0)
        return plane.distance - corner.dot(plane.normal)
    }

    // MARK: - A box that moves

    /// Follows the way through the tree, near parts before far ones (`CM_RecursiveHullCheck`).
    ///
    /// - Parameters:
    ///   - tree: The tree.
    ///   - root: Where to start.
    ///   - workspace: What the trace may write to.
    private mutating func sweep(
        through tree: CollisionTree, below root: Int, using workspace: inout TraceWorkspace
    ) {
        workspace.segments.removeAll(keepingCapacity: true)
        workspace.segments.append(
            TraceWorkspace.Segment(
                number: root, startFraction: 0, endFraction: 1, start: query.start, end: query.end))
        while var segment = workspace.segments.popLast() {
            // Nothing in this part counts once something nearer has been hit.
            while result.fraction > segment.startFraction {
                guard segment.number >= 0 else {
                    clip(toLeaf: -1 - segment.number, in: tree, marks: &workspace.marks)
                    break
                }
                if let far = cut(&segment, at: tree.nodes[segment.number], in: tree) {
                    workspace.segments.append(far)
                }
            }
        }
    }

    /// Moves a part of the way down to the children of a node.
    ///
    /// - Parameters:
    ///   - segment: The part, which becomes the one on the near side of the node's plane.
    ///   - node: The node.
    ///   - tree: The tree.
    /// - Returns: The part on the far side, or `nil` if the box stays on one side.
    private func cut(
        _ segment: inout TraceWorkspace.Segment, at node: CollisionTree.Node, in tree: CollisionTree
    ) -> TraceWorkspace.Segment? {
        let plane = tree.planes[node.plane]
        let start = plane.offset(of: segment.start)
        let end = plane.offset(of: segment.end)
        let offset = reach(towards: plane)
        if start >= offset, end >= offset {
            segment.number = node.front
            return nil
        }
        if start < -offset, end < -offset {
            segment.number = node.back
            return nil
        }
        // The crossing point is put a little on the near side.
        var near: Float = 1
        var far: Float = 0
        if start != end {
            let inverse = Double(Float(1 / Double(start - end)))
            if start < end {
                far = Float((Double(start + offset) + Self.distanceEpsilon) * inverse)
                near = Float((Double(start - offset) + Self.distanceEpsilon) * inverse)
            } else {
                far = Float((Double(start - offset) - Self.distanceEpsilon) * inverse)
                near = Float((Double(start + offset) + Self.distanceEpsilon) * inverse)
            }
        }
        var beyond = segment.starting(at: min(max(far, 0), 1))
        beyond.number = start < end ? node.front : node.back
        segment = segment.ending(at: min(max(near, 0), 1))
        segment.number = start < end ? node.back : node.front
        return beyond
    }

    /// Returns how far the box reaches towards a plane.
    ///
    /// - Parameter plane: The plane.
    /// - Returns: The distance from the box's origin.
    private func reach(towards plane: Plane) -> Float {
        if let axis = plane.kind.axis { return extents[axis] }
        if isPoint { return 0 }
        // C's fabs gives a double, so the sum is one too.
        let parts = extents * plane.normal
        return Float(abs(Double(parts.x)) + abs(Double(parts.y)) + abs(Double(parts.z)))
    }

    /// Clips the way at the brushes of a leaf (`CM_TraceToLeaf`).
    ///
    /// - Parameters:
    ///   - leaf: The position of the leaf.
    ///   - tree: The tree.
    ///   - marks: The marks on the brushes.
    private mutating func clip(toLeaf leaf: Int, in tree: CollisionTree, marks: inout TraceWorkspace.BrushMarks) {
        guard !tree.leafs[leaf].contents.isDisjoint(with: query.mask) else { return }
        var position = tree.leafs[leaf].brushes.lowerBound
        while position < tree.leafs[leaf].brushes.upperBound {
            let index = Int(tree.leafBrushes[position])
            position += 1
            guard marks.mark(index), !tree.brushes[index].contents.isDisjoint(with: query.mask) else { continue }
            clip(to: tree.brushes[index], in: tree)
            if result.fraction == 0 { return }
        }
    }

    /// Clips the way at one brush (`CM_ClipBoxToBrush`).
    ///
    /// - Parameters:
    ///   - brush: The brush.
    ///   - tree: The tree.
    private mutating func clip(to brush: CollisionTree.Brush, in tree: CollisionTree) {
        guard !brush.sides.isEmpty else { return }
        var enter: Float = -1
        var leave: Float = 1
        var entrySide: Int?
        var getsOut = false
        var startsOutside = false
        var position = brush.sides.lowerBound
        while position < brush.sides.upperBound {
            let plane = tree.planes[tree.sides[position].plane]
            let distance = isPoint ? plane.distance : distance(to: plane)
            let start = query.start.dot(plane.normal) - distance
            let end = query.end.dot(plane.normal) - distance
            if end > 0 { getsOut = true }
            if start > 0 { startsOutside = true }
            // Completely in front of a side, the way doesn't meet the brush.
            if start > 0, end >= start { return }
            if start > 0 || end > 0 {
                if start > end {
                    let fraction = Float((Double(start) - Self.distanceEpsilon) / Double(start - end))
                    if fraction > enter {
                        enter = fraction
                        entrySide = position
                    }
                } else {
                    leave = min(leave, Float((Double(start) + Self.distanceEpsilon) / Double(start - end)))
                }
            }
            position += 1
        }
        guard startsOutside else {
            result.startsSolid = true
            if !getsOut { result.isAllSolid = true }
            return
        }
        guard enter < leave, enter > -1, enter < result.fraction, let entrySide else { return }
        result.fraction = max(enter, 0)
        result.normal = tree.planes[tree.sides[entrySide].plane].normal
        result.surface = tree.surfaces[tree.sides[entrySide].surface]
        result.contents = brush.contents
    }
}

extension TraceWorkspace.Segment {
    /// Returns the part up to a point of this one.
    ///
    /// - Parameter fraction: The point, from 0 for this part's start to 1 for its end.
    /// - Returns: The part.
    fileprivate func ending(at fraction: Float) -> Self {
        var part = self
        part.endFraction = startFraction + (endFraction - startFraction) * fraction
        part.end = start + fraction * (end - start)
        return part
    }

    /// Returns the part from a point of this one on.
    ///
    /// - Parameter fraction: The point, from 0 for this part's start to 1 for its end.
    /// - Returns: The part.
    fileprivate func starting(at fraction: Float) -> Self {
        var part = self
        part.startFraction = startFraction + (endFraction - startFraction) * fraction
        part.start = start + fraction * (end - start)
        return part
    }
}
