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
