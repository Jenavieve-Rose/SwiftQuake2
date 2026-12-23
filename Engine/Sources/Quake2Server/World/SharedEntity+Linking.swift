// SPDX-License-Identifier: GPL-2.0-or-later
// The parts of SV_LinkEdict in id's server/sv_world.c that look at one entity only.
import Quake2Collision
import Quake2Foundation
import Quake2Game
import Quake2Networking

extension SharedEntity {
    /// Works out the size, the box in the map and what clients are told of the shape.
    ///
    /// - Parameter findLeafs: Takes the new box in the map and returns the leafs that it touches.
    /// - Returns: What `findLeafs` returned.
    mutating func updateBoxes(_ findLeafs: (BoundingBox) -> TouchedLeafs) -> TouchedLeafs {
        size = box.maximum - box.minimum
        state.solid = packedShape
        if solidity == .brushModel, state.angles != .zero {
            // Whichever way it is turned, it stays within its farthest corner's distance on each axis.
            let reach = max(
                abs(box.minimum.x), abs(box.minimum.y), abs(box.minimum.z),
                abs(box.maximum.x), abs(box.maximum.y), abs(box.maximum.z))
            absoluteBox = BoundingBox(from: state.origin - reach, to: state.origin + reach)
        } else {
            absoluteBox = BoundingBox(from: state.origin + box.minimum, to: state.origin + box.maximum)
        }
        // A move stops a little short of what it hits, so boxes that nearly touch have to count.
        absoluteBox.minimum -= 1
        absoluteBox.maximum += 1
        return findLeafs(absoluteBox)
    }

    /// The shape as it is sent for prediction: the box in steps of 8 units, 31 for a brush model, or 0.
    private var packedShape: UInt16 {
        switch solidity {
        case .brushModel: return 31
        case .box where !flags.contains(.deadMonster):
            let side = Self.steps(box.maximum.x, limit: 31)
            let below = Self.steps(-box.minimum.z, limit: 31)
            let above = Self.steps(box.maximum.z + 32, limit: 63)
            return above << 10 | below << 5 | side
        case .none, .trigger, .box: return 0
        }
    }

    /// Returns a length in steps of 8 units.
    ///
    /// - Parameters:
    ///   - length: The length in units.
    ///   - limit: The most steps.
    /// - Returns: The whole steps, from 1 to `limit`.
    private static func steps(_ length: Float, limit: Int32) -> UInt16 {
        UInt16(min(max(Int32(truncatingLikeX86: Double(length / 8)), 1), limit))
    }

    /// Notes the areas and clusters that the entity touches.
    ///
    /// - Parameters:
    ///   - leafs: The leafs that its box touches.
    ///   - node: The lowest node of the map's tree that holds the box, or `nil` if a single leaf does.
    ///   - isCut: `true` if there may be more leafs than `leafs` has.
    /// - Returns: How often a leaf was in neither of the two areas noted so far. A door lies across two at most.
    mutating func updateVisibility(_ leafs: [CollisionMap.Leaf], topNode node: Int?, isCut: Bool) -> Int {
        area = 0
        secondArea = 0
        var extraAreas = 0
        for leaf in leafs where leaf.area != 0 {
            if area == 0 || area == leaf.area {
                area = leaf.area
            } else {
                if secondArea != 0, secondArea != leaf.area { extraAreas += 1 }
                secondArea = leaf.area
            }
        }
        var count = 0
        var isFull = isCut
        if !isFull {
            for case let cluster? in leafs.lazy.map(\.cluster) {
                let number = Int32(cluster)
                if (0..<count).contains(where: { clusters[$0] == number }) { continue }
                guard count < Self.clusterLimit else {
                    isFull = true
                    break
                }
                clusters[count] = number
                count += 1
            }
        }
        clusterCount = isFull ? nil : count
        if isFull { topNode = node ?? -1 }
        return extraAreas
    }
}
