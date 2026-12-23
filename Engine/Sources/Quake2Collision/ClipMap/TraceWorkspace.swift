// SPDX-License-Identifier: GPL-2.0-or-later
// checkcount, box_planes and the trace_ globals of id's qcommon/cmodel.c.
import Quake2Foundation

/// What a trace needs to remember while it runs.
///
/// Each thread of work keeps one and uses it for all its traces, so that a trace takes no memory of its own. What a
/// workspace was used for before makes no difference to the results.
///
/// ```swift
/// var workspace = TraceWorkspace()
/// for query in queries { results.append(map.trace(query, using: &workspace)) }
/// ```
public struct TraceWorkspace: Sendable {
    /// The far part of a way that a plane cut, which waits until the near part is done.
    struct Segment: Sendable {
        /// The node or leaf that the part goes through.
        var number: Int

        /// Where on the whole way the part starts, from 0 to 1.
        var startFraction: Float

        /// Where on the whole way the part ends.
        var endFraction: Float

        /// The place where the part starts.
        var start: SIMD3<Float>

        /// The place where the part ends.
        var end: SIMD3<Float>
    }

    /// The marks that keep a trace from testing a brush twice.
    struct BrushMarks: Sendable {
        /// The number of the last trace that tested each brush (`checkcount` of `cbrush_t`).
        private var marks: [UInt32] = []

        /// The number of the current trace (`checkcount`).
        private var current: UInt32 = 0

        /// Starts another trace.
        ///
        /// - Parameter brushCount: The number of brushes that it can meet.
        mutating func begin(brushCount: Int) {
            if marks.count < brushCount {
                marks.append(contentsOf: repeatElement(0, count: brushCount - marks.count))
            }
            current &+= 1
            guard current == 0 else { return }
            // After four thousand million traces the numbers start again.
            for index in marks.indices { marks[index] = 0 }
            current = 1
        }

        /// Marks a brush.
        ///
        /// - Parameter brush: The position of the brush.
        /// - Returns: Whether the trace meets it for the first time.
        mutating func mark(_ brush: Int) -> Bool {
            guard marks[brush] != current else { return false }
            marks[brush] = current
            return true
        }
    }

    /// The tree of a box, which gets the size of whatever box a trace runs against.
    var boxTree = CollisionTree()

    /// The marks on the brushes.
    var marks = BrushMarks()

    /// The parts of the way that wait.
    var segments: [Segment] = []

    /// The nodes and leafs that wait while the leafs around a box are looked for.
    var waiting: [Int] = []

    /// Creates a workspace.
    public init() {}
}
