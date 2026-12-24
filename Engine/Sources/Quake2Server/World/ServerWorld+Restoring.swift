// SPDX-License-Identifier: GPL-2.0-or-later
// What stands in for SV_ClearWorld and SV_LinkEdict when a saved game is loaded (bug B-9.21).
import Quake2Collision
import Quake2Foundation
import Quake2Game
public import Quake2Networking

extension ServerWorld {
    /// The entities that others can touch or notice, in the order in which a search finds them.
    ///
    /// - Complexity: O(*n*), where *n* is the number of such entities.
    public var linkOrder: [EntityNumber] { tree.all }

    /// Puts entities of a saved game into the world as they were, in place of all that are there.
    ///
    /// Their boxes and clusters stand in ``SharedEntity``, so nothing is worked out anew.
    ///
    /// - Parameter order: The entities, as ``linkOrder`` gave them.
    public mutating func restoreLinks(_ order: [EntityNumber]) {
        tree = AreaTree(bounds: map.models.first?.bounds ?? .point)
        links = Array(repeating: nil, count: entities.count)
        for number in order {
            let entity = entities[number.index]
            guard let kind = entity.solidity.kind else { continue }
            links[number.index] = tree.insert(number, box: entity.absoluteBox, kind: kind)
        }
    }
}
