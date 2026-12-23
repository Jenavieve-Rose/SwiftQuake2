// SPDX-License-Identifier: GPL-2.0-or-later
// The position test of CM_BoxTrace, CM_TestInLeaf and CM_TestBoxInBrush of id's qcommon/cmodel.c.
import Quake2Foundation

/// The trace of a box that stays where it is.
extension TraceWalk {
    /// How far around the box its leafs are looked for (`CM_BoxTrace`).
    private static let searchMargin: Float = 1

    /// Finds out whether the box fits where it is.
    ///
    /// - Parameters:
    ///   - tree: The tree.
    ///   - root: Where to start.
    ///   - workspace: What the trace may write to.
    mutating func testPosition(
        in tree: CollisionTree, below root: Int, using workspace: inout TraceWorkspace
    ) {
        let place = query.box.offset(by: query.start)
        let around = BoundingBox(from: place.minimum - Self.searchMargin, to: place.maximum + Self.searchMargin)
        workspace.waiting.removeAll(keepingCapacity: true)
        workspace.waiting.append(root)
        while let number = workspace.waiting.popLast() {
            guard number >= 0 else {
                testLeaf(-1 - number, in: tree, marks: &workspace.marks)
                if result.isAllSolid { return }
                continue
            }
            let node = tree.nodes[number]
            let side = tree.planes[node.plane].side(ofBoxFrom: around.minimum, to: around.maximum)
            if side != .front { workspace.waiting.append(node.back) }
            if side != .back { workspace.waiting.append(node.front) }
        }
    }

    /// Tests the box against the brushes of a leaf (`CM_TestInLeaf`).
    ///
    /// - Parameters:
    ///   - leaf: The position of the leaf.
    ///   - tree: The tree.
    ///   - marks: The marks on the brushes.
    private mutating func testLeaf(_ leaf: Int, in tree: CollisionTree, marks: inout TraceWorkspace.BrushMarks) {
        guard !tree.leafs[leaf].contents.isDisjoint(with: query.mask) else { return }
        var position = tree.leafs[leaf].brushes.lowerBound
        while position < tree.leafs[leaf].brushes.upperBound {
            let index = Int(tree.leafBrushes[position])
            position += 1
            guard marks.mark(index), !tree.brushes[index].contents.isDisjoint(with: query.mask) else { continue }
            testBrush(tree.brushes[index], in: tree)
            if result.fraction == 0 { return }
        }
    }

    /// Tests the box against one brush (`CM_TestBoxInBrush`).
    ///
    /// - Parameters:
    ///   - brush: The brush.
    ///   - tree: The tree.
    private mutating func testBrush(_ brush: CollisionTree.Brush, in tree: CollisionTree) {
        guard !brush.sides.isEmpty else { return }
        var position = brush.sides.lowerBound
        while position < brush.sides.upperBound {
            let plane = tree.planes[tree.sides[position].plane]
            position += 1
            // Completely in front of one side is outside.
            if query.start.dot(plane.normal) - distance(to: plane) > 0 { return }
        }
        result.startsSolid = true
        result.isAllSolid = true
        result.fraction = 0
        result.contents = brush.contents
    }
}
