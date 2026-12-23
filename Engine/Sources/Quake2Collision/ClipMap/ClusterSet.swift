// SPDX-License-Identifier: GPL-2.0-or-later
// The bit vectors that CM_ClusterPVS returns and the results of CM_BoxLeafnums, of id's qcommon/cmodel.c.

/// Some of a map's clusters: those that can be seen or heard from a place.
///
/// ```swift
/// let audible = map.clusters(from: map.leafs[map.leaf(at: origin)].cluster, by: .hearing)
/// if audible.contains(listener) { play() }
/// ```
public struct ClusterSet: Sendable, Hashable {
    /// One bit for each cluster, the lowest bit of the first byte for cluster 0.
    public let bytes: [UInt8]

    /// Creates a set from its bits.
    ///
    /// - Parameter bytes: One bit for each cluster.
    public init(bytes: [UInt8]) {
        self.bytes = bytes
    }

    /// Returns whether a cluster is in the set.
    ///
    /// - Parameter cluster: The cluster. One that the map doesn't have is in no set.
    /// - Returns: `true` if it is.
    public func contains(_ cluster: Int) -> Bool {
        cluster >= 0 && cluster / 8 < bytes.count && bytes[cluster / 8] & (1 << (cluster % 8)) != 0
    }
}

/// The leafs that a box touches (`CM_BoxLeafnums`).
public struct TouchedLeafs: Sendable, Hashable {
    /// The positions of the leafs, those in front of a plane before those behind it.
    public let leafs: [Int]

    /// The first node whose plane cuts the box, with all the leafs below it, or `nil` if the box lies in one leaf.
    public let topNode: Int?

    /// Creates a list.
    ///
    /// - Parameters:
    ///   - leafs: The positions of the leafs.
    ///   - topNode: The first node whose plane cuts the box.
    public init(leafs: [Int], topNode: Int?) {
        self.leafs = leafs
        self.topNode = topNode
    }
}
