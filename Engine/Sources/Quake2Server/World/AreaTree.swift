// SPDX-License-Identifier: GPL-2.0-or-later
// areanode_t and the functions around it in id's server/sv_world.c.
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// The map's box cut in halves four times, so that a search looks only at entities nearby.
///
/// Each entity is in the list of the smallest part that holds all of it. ``ServerWorld`` builds the tree with the map.
/// The order of the lists and of the walk decides which of two things is touched first, so both are id's.
struct AreaTree: Sendable {
    /// Where an entity is linked in.
    struct Link: Sendable, Hashable {
        /// The part of the map.
        let node: Int

        /// Which of its two lists.
        let kind: AreaKind
    }

    /// One part of the map (`areanode_t`).
    private struct Node: Sendable {
        /// Where the part is cut in two, or `nil` for the smallest.
        var cut: Cut?

        /// The entities that stop things, the first linked first.
        var solids: [EntityNumber] = []

        /// The triggers, the first linked first.
        var triggers: [EntityNumber] = []
    }

    /// Where a part is cut in two.
    private struct Cut: Sendable {
        /// The axis across the cut: 0 for x, 1 for y.
        let axis: Int

        /// The place on the axis.
        let distance: Float

        /// The part above the cut.
        let upper: Int

        /// The part below the cut.
        let lower: Int
    }

    /// How often the map is cut (`AREA_DEPTH`).
    private static let depth = 4

    /// The parts, the whole map first.
    private var nodes: [Node] = []

    /// Creates the tree of a map, with nothing in it (`SV_ClearWorld`).
    ///
    /// - Parameter bounds: The box around the map.
    init(bounds: BoundingBox) {
        _ = addNode(bounds, depth: 0)
    }

    /// Adds a part and the parts it is cut into (`SV_CreateAreaNode`).
    ///
    /// - Parameters:
    ///   - bounds: The part's box.
    ///   - depth: How often the map was cut to get it.
    /// - Returns: The part's place in ``nodes``.
    private mutating func addNode(_ bounds: BoundingBox, depth: Int) -> Int {
        let index = nodes.count
        nodes.append(Node())
        guard depth < Self.depth else { return index }
        let size = bounds.maximum - bounds.minimum
        let axis = size.x > size.y ? 0 : 1
        let distance = Float(0.5 * Double(bounds.maximum[axis] + bounds.minimum[axis]))
        var above = bounds
        var below = bounds
        above.minimum[axis] = distance
        below.maximum[axis] = distance
        let upper = addNode(above, depth: depth + 1)
        let lower = addNode(below, depth: depth + 1)
        nodes[index].cut = Cut(axis: axis, distance: distance, upper: upper, lower: lower)
        return index
    }

    /// Puts an entity at the end of the list of the smallest part that holds it.
    ///
    /// - Parameters:
    ///   - entity: The entity.
    ///   - box: Its box in the map.
    ///   - kind: Which list it belongs in.
    /// - Returns: Where it is now, for ``remove(_:from:)``.
    mutating func insert(_ entity: EntityNumber, box: BoundingBox, kind: AreaKind) -> Link {
        var index = 0
        while let cut = nodes[index].cut {
            if box.minimum[cut.axis] > cut.distance {
                index = cut.upper
            } else if box.maximum[cut.axis] < cut.distance {
                index = cut.lower
            } else {
                break
            }
        }
        switch kind {
        case .solid: nodes[index].solids.append(entity)
        case .trigger: nodes[index].triggers.append(entity)
        }
        return Link(node: index, kind: kind)
    }

    /// Takes an entity out of its list.
    ///
    /// - Parameters:
    ///   - entity: The entity.
    ///   - link: Where it is.
    mutating func remove(_ entity: EntityNumber, from link: Link) {
        switch link.kind {
        case .solid: nodes[link.node].solids.removeAll { $0 == entity }
        case .trigger: nodes[link.node].triggers.removeAll { $0 == entity }
        }
    }

    /// Every entity, in the order in which a search finds them.
    ///
    /// - Complexity: O(*n*), where *n* is the number of entities.
    var all: [EntityNumber] { nodes.flatMap { $0.solids + $0.triggers } }

    /// Calls a function with each list that a box can reach into, in id's order (`SV_AreaEdicts_r`).
    ///
    /// - Parameters:
    ///   - box: The box.
    ///   - kind: Which lists are wanted.
    ///   - visit: Takes the entities of one part of the map, and returns `false` to leave out the parts below it.
    func visitLists(in box: BoundingBox, of kind: AreaKind, _ visit: ([EntityNumber]) -> Bool) {
        visitLists(from: 0, in: box, of: kind, visit)
    }

    /// Does the work of ``visitLists(in:of:_:)`` for one part of the map and those below it.
    ///
    /// - Parameters:
    ///   - index: The part.
    ///   - box: The box.
    ///   - kind: Which lists are wanted.
    ///   - visit: Takes the entities of one part of the map, and returns `false` to leave out the parts below it.
    private func visitLists(
        from index: Int, in box: BoundingBox, of kind: AreaKind, _ visit: ([EntityNumber]) -> Bool
    ) {
        let list = kind == .solid ? nodes[index].solids : nodes[index].triggers
        guard visit(list), let cut = nodes[index].cut else { return }
        if box.maximum[cut.axis] > cut.distance { visitLists(from: cut.upper, in: box, of: kind, visit) }
        if box.minimum[cut.axis] < cut.distance { visitLists(from: cut.lower, in: box, of: kind, visit) }
    }
}
