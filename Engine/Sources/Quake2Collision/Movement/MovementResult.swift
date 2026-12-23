// SPDX-License-Identifier: GPL-2.0-or-later
// The results in pmove_t of id's game/q_shared.h.
public import Quake2Foundation

/// The things that a player touched during a command, in order (`touchents`).
///
/// They lie in the value itself, so that a command takes no memory of its own.
public struct TouchedEntities<Entity: Sendable>: Sendable {
    /// The largest number of things that are kept (`MAXTOUCH`).
    public static var capacity: Int { 32 }

    /// The things, and `nil` in the places that are free.
    private var places = InlineArray<32, Entity?>(repeating: nil)

    /// The number of things.
    public private(set) var count = 0

    /// Creates an empty list.
    init() {}

    /// Returns one of the things.
    ///
    /// - Parameter index: The position. The same thing can come more than once.
    /// - Returns: The thing, or `nil` past the end.
    public subscript(index: Int) -> Entity? {
        index >= 0 && index < count ? places[index] : nil
    }

    /// Adds a thing, unless the list is full.
    ///
    /// - Parameter entity: The thing, or `nil` to add nothing.
    mutating func append(_ entity: Entity?) {
        guard let entity, count < Self.capacity else { return }
        places[count] = entity
        count += 1
    }
}

/// What a command did to a player (`pmove_t`).
///
/// ```swift
/// let result = PlayerMovement.run(command, from: state, in: &world)
/// state = result.state
/// if result.liquidDepth == 3 { holdBreath() }
/// ```
public struct MovementResult<Entity: Sendable>: Sendable {
    /// The player after the command.
    public internal(set) var state: MovementState

    /// The command, which has been emptied of its movement for a player who can't move.
    public internal(set) var command: UserCommand

    /// What the player touched.
    public internal(set) var touched = TouchedEntities<Entity>()

    /// Where the player looks, as pitch, yaw and roll in degrees.
    public internal(set) var viewAngles = SIMD3<Float>.zero

    /// How high the eyes are above the player's origin.
    public internal(set) var viewHeight: Float = 0

    /// The player's box, or ``BoundingBox/point`` for one who flies through everything or is frozen.
    public internal(set) var box = BoundingBox.point

    /// What the player stands on, or `nil` in the air.
    public internal(set) var ground: Entity?

    /// What the player's feet are in, or nothing unless that is a liquid (`watertype`).
    public internal(set) var liquid: Contents = []

    /// How deep the player is in it: 0 not at all, 1 the feet, 2 the waist, 3 the eyes (`waterlevel`).
    public internal(set) var liquidDepth = 0
}
