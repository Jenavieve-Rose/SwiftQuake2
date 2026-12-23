// SPDX-License-Identifier: GPL-2.0-or-later
// CM_BoxTrace and CM_TransformedBoxTrace of id's qcommon/cmodel.c.
public import Quake2Foundation

extension CollisionMap {
    /// Sweeps a box through the map, or past one of its models or another box (`CM_BoxTrace`,
    /// `CM_TransformedBoxTrace`).
    ///
    /// - Parameters:
    ///   - query: What to sweep, from where to where.
    ///   - shape: What can be hit.
    ///   - placement: Where the shape is, or `nil` for the place that the map gives it.
    ///   - workspace: What the trace may write to.
    /// - Returns: How far the box got, and what stopped it.
    public func trace(
        _ query: TraceQuery, against shape: CollisionShape = .world, placedAt placement: Placement? = nil,
        using workspace: inout TraceWorkspace
    ) -> TraceResult {
        guard let placement else { return walk(query, against: shape, using: &workspace) }
        var axes: AngleAxes?
        if case .model = shape { axes = placement.axes }
        var local = query
        local.start = placement.local(query.start, axes: axes)
        local.end = placement.local(query.end, axes: axes)
        var result = walk(local, against: shape, using: &workspace)
        if let axes, result.fraction != 1 {
            // Turned back with the same axes, so it is right for any angles (bug B-4.4).
            let normal = result.normal
            result.normal = normal.x * axes.forward - normal.y * axes.right + normal.z * axes.up
        }
        result.end = query.start + result.fraction * (query.end - query.start)
        return result
    }

    /// Sweeps a box through a shape that is where the map has it.
    ///
    /// - Parameters:
    ///   - query: What to sweep.
    ///   - shape: What can be hit.
    ///   - workspace: What the trace may write to.
    /// - Returns: How far the box got.
    private func walk(
        _ query: TraceQuery, against shape: CollisionShape, using workspace: inout TraceWorkspace
    ) -> TraceResult {
        var walk = TraceWalk(query)
        switch shape {
        case .model(let index): walk.run(through: tree, below: models[index].root, using: &workspace)
        case .box(let box):
            workspace.boxTree.setBox(box)
            walk.run(through: workspace.boxTree, below: 0, using: &workspace)
        }
        return walk.result
    }

    /// Sweeps many boxes through the map, for tests and tools.
    ///
    /// - Parameters:
    ///   - queries: What to sweep.
    ///   - execution: Whether to do it side by side. The results are the same.
    /// - Returns: The results in the order of the queries.
    public func traces(_ queries: [TraceQuery], execution: StageExecution) async -> [TraceResult] {
        let batchSize = 512
        let batches = stride(from: 0, to: queries.count, by: batchSize).map {
            $0..<min($0 + batchSize, queries.count)
        }
        let results = await execution.map(batches) { batch in
            var workspace = TraceWorkspace()
            return queries[batch].map { trace($0, using: &workspace) }
        }
        return results.flatMap(\.self)
    }
}
