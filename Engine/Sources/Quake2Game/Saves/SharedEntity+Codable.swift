// SPDX-License-Identifier: GPL-2.0-or-later
// The part of WriteEdict and ReadEdict in id's game/g_save.c for the fields that the server shares.
import Quake2Foundation
import Quake2Networking

extension SharedEntity: Codable {
    /// The names of the fields in a saved game.
    private enum CodingKeys: String, CodingKey {
        /// What the clients are told.
        case state

        /// Whether there is an entity.
        case isInUse

        /// Which use of the place it is.
        case generation

        /// How many times it was linked.
        case linkCount

        /// How the server treats it.
        case flags

        /// Its box around the origin.
        case box

        /// Its box in the map.
        case absoluteBox

        /// The length of the box's sides.
        case size

        /// What it does to things that move into it.
        case solidity

        /// What stops it.
        case clipMask

        /// Whom it belongs to.
        case owner

        /// How many clusters count.
        case clusterCount

        /// The clusters, those that no longer count included.
        case clusters

        /// The lowest node that holds it.
        case topNode

        /// Its area.
        case area

        /// Its second area.
        case secondArea
    }

    /// Reads an entity from a saved game.
    ///
    /// The clusters, node and areas are numbers of the map's, which isn't known here. Whoever puts the entity into a
    /// world checks them (``GameEngine/restoreLinks(_:)``).
    ///
    /// - Parameter decoder: Where it comes from.
    /// - Throws: `DecodingError` if a field is missing or can't have its value.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(number: .world)
        state = try container.decode(EntityState.self, forKey: .state)
        isInUse = try container.decode(Bool.self, forKey: .isInUse)
        generation = try container.decode(UInt32.self, forKey: .generation)
        linkCount = Int(try container.decode(UInt32.self, forKey: .linkCount))
        flags = try container.decode(ServerFlags.self, forKey: .flags)
        box = try container.decode(BoundingBox.self, forKey: .box)
        absoluteBox = try container.decode(BoundingBox.self, forKey: .absoluteBox)
        size = try container.decode(SIMD3<Float>.self, forKey: .size)
        solidity = try container.decode(Solidity.self, forKey: .solidity)
        clipMask = try container.decode(Contents.self, forKey: .clipMask)
        owner = try container.decodeIfPresent(EntityReference.self, forKey: .owner)
        clusterCount = try container.decodeIfPresent(Int.self, forKey: .clusterCount)
        let saved = try container.decode([Int32].self, forKey: .clusters)
        guard saved.count == Self.clusterLimit, 0...Self.clusterLimit ~= clusterCount ?? 0 else {
            throw DecodingError.dataCorruptedError(
                forKey: .clusters, in: container, debugDescription: "bad number of clusters")
        }
        for (index, cluster) in saved.enumerated() { clusters[index] = cluster }
        topNode = try container.decode(Int.self, forKey: .topNode)
        area = try container.decode(Int.self, forKey: .area)
        secondArea = try container.decode(Int.self, forKey: .secondArea)
    }

    /// Writes the entity to a saved game.
    ///
    /// - Parameter encoder: Where it goes.
    /// - Throws: `EncodingError` if it can't be written.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(state, forKey: .state)
        try container.encode(isInUse, forKey: .isInUse)
        try container.encode(generation, forKey: .generation)
        try container.encode(UInt32(clamping: linkCount), forKey: .linkCount)
        try container.encode(flags, forKey: .flags)
        try container.encode(box, forKey: .box)
        try container.encode(absoluteBox, forKey: .absoluteBox)
        try container.encode(size, forKey: .size)
        try container.encode(solidity, forKey: .solidity)
        try container.encode(clipMask, forKey: .clipMask)
        try container.encodeIfPresent(owner, forKey: .owner)
        try container.encodeIfPresent(clusterCount, forKey: .clusterCount)
        try container.encode(clusters.indices.map { clusters[$0] }, forKey: .clusters)
        try container.encode(topNode, forKey: .topNode)
        try container.encode(area, forKey: .area)
        try container.encode(secondArea, forKey: .secondArea)
    }
}
