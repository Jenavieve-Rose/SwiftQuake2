// SPDX-License-Identifier: GPL-2.0-or-later
// struct edict_s of id's game/game.h.
public import Quake2Foundation
public import Quake2Networking

/// The part of an entity that the game and the server both use (`edict_s`).
///
/// The server's world holds one for each of the 1,024 places. The game reads and changes them there, and keeps what
/// only it needs in a list of its own under the same number. After a change of ``solidity``, ``box`` or the place in
/// ``state``, the game links the entity again; linking fills in ``size``, ``absoluteBox``, the clusters and the areas.
///
/// ```swift
/// world[crate].isInUse = true
/// world[crate].solidity = .box
/// world[crate].box = BoundingBox(from: SIMD3(-16, -16, 0), to: SIMD3(16, 16, 40))
/// world.link(crate)
/// ```
public struct SharedEntity: Sendable {
    /// The most clusters that an entity remembers (`MAX_ENT_CLUSTERS`).
    public static let clusterLimit = 16

    /// What the clients are told.
    public var state: EntityState

    /// A Boolean value that indicates whether there is an entity in this place.
    public var isInUse = false

    /// Which use of the place this is.
    ///
    /// The game adds one whenever it frees the entity, and so ends every ``EntityReference`` to it.
    public var generation: UInt32 = 0

    /// How many times the entity was linked.
    ///
    /// The game compares it to find out whether something moved, and sets it to 0 with a new entity.
    public var linkCount = 0

    /// How the server treats the entity.
    public var flags: ServerFlags = []

    /// The entity's box around its origin.
    public var box = BoundingBox.point

    /// The box in the map, one unit larger on each side.
    public var absoluteBox = BoundingBox.point

    /// The length of each side of ``box``.
    public var size = SIMD3<Float>.zero

    /// What the entity does to things that move into it.
    public var solidity = Solidity.none

    /// What stops the entity when it moves.
    public var clipMask: Contents = []

    /// The entity that this one belongs to and passes through, such as the player who fired a rocket.
    public var owner: EntityReference?

    /// How many of ``clusters`` count, or `nil` if there were too many and ``topNode`` stands for them.
    public var clusterCount: Int? = 0

    /// The clusters that the entity touches.
    ///
    /// Only the first ``clusterCount`` count, but the others keep what they held. A beam is seen from the first one
    /// even if the entity now touches none (`sv_ents.c`).
    public var clusters = InlineArray<16, Int32>(repeating: 0)

    /// The lowest node of the map's tree that holds all of the entity, as it was when ``clusterCount`` last was `nil`.
    public var topNode = 0

    /// The area that the entity is in, or 0 for none.
    public var area = 0

    /// The second area of an entity that lies across two, such as a door, or 0.
    public var secondArea = 0

    /// Creates the empty place of an entity.
    ///
    /// - Parameter number: The place in the list.
    public init(number: EntityNumber) {
        state = EntityState(number: number)
    }
}

/// What an entity does to things that move into it (`solid_t`).
///
/// ```swift
/// world[door].solidity = .brushModel
/// ```
public enum Solidity: Int32, Sendable, Codable {
    /// Nothing: other things pass through (`SOLID_NOT`).
    case none

    /// It notices what is inside it, but stops nothing (`SOLID_TRIGGER`).
    case trigger

    /// It stops things with its box (`SOLID_BBOX`).
    case box

    /// It stops things with the shape of its brush model (`SOLID_BSP`).
    case brushModel
}

/// How the server treats an entity (`svflags`).
///
/// ```swift
/// world[corpse].flags.insert(.deadMonster)
/// ```
public struct ServerFlags: OptionSet, Sendable, Hashable, Codable {
    /// The flags as id's number.
    public let rawValue: Int32

    /// Creates flags from id's number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// No client is told of the entity, even if it has effects (`SVF_NOCLIENT`).
    public static let hidden = ServerFlags(rawValue: 1)

    /// Only moves that look for dead monsters are stopped (`SVF_DEADMONSTER`).
    public static let deadMonster = ServerFlags(rawValue: 2)

    /// The entity is a monster (`SVF_MONSTER`).
    public static let monster = ServerFlags(rawValue: 4)
}
