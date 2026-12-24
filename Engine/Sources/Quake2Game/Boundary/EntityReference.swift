// SPDX-License-Identifier: GPL-2.0-or-later
// What the pointers between entities of id's game/game.h become.
public import Quake2Networking

/// A lasting reference to an entity, which doesn't follow the place in the list to its next owner.
///
/// The game frees an entity and gives its place to a new one. A pointer of id's then meant the new entity. A
/// reference also holds which use of the place it was made for, so it leads nowhere once the entity is gone. The
/// world makes references and follows them.
///
/// ```swift
/// world[grenade].owner = world.reference(to: player)
/// ```
public struct EntityReference: Sendable, Hashable {
    /// The entity's place in the list.
    public let number: EntityNumber

    /// Which use of the place is meant: the entity's ``SharedEntity/generation``.
    public let generation: UInt32

    /// Creates a reference.
    ///
    /// - Parameters:
    ///   - number: The entity's place in the list.
    ///   - generation: Which use of the place is meant.
    public init(number: EntityNumber, generation: UInt32) {
        self.number = number
        self.generation = generation
    }
}

extension EntityReference: Codable {
    /// How many entities there can be, by which ``generation`` is multiplied in a saved game.
    private static let places = UInt64(MessageLimits.entityCount)

    /// Reads a reference from a saved game, where it is one number.
    ///
    /// - Parameter decoder: Where it comes from.
    /// - Throws: `DecodingError` if the number is too large.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let (generation, place) = try container.decode(UInt64.self).quotientAndRemainder(dividingBy: Self.places)
        guard let generation = UInt32(exactly: generation), let number = EntityNumber(Int(place)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "bad reference to an entity")
        }
        self.init(number: number, generation: generation)
    }

    /// Writes the reference to a saved game, as one number.
    ///
    /// - Parameter encoder: Where it goes.
    /// - Throws: `EncodingError` if it can't be written.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(UInt64(generation) * Self.places + UInt64(number.index))
    }
}
