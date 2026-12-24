// SPDX-License-Identifier: GPL-2.0-or-later
// entity_state_t and entity_event_t of id's game/q_shared.h.

/// Everything that a client knows about an entity in one frame (`entity_state_t`).
///
/// ```swift
/// if let number = EntityNumber(200) {
///     var state = EntityState(number: number)
///     state.origin = SIMD3(128, 0, 24)
/// }
/// ```
public struct EntityState: Sendable, Hashable, Codable {
    /// Which entity it is.
    public var number: EntityNumber

    /// The place.
    public var origin = SIMD3<Float>.zero

    /// Pitch, yaw and roll in degrees.
    public var angles = SIMD3<Float>.zero

    /// The place in the frame before, or the far end of a beam.
    public var oldOrigin = SIMD3<Float>.zero

    /// What the entity looks like.
    public var model = ModelIndex.none

    /// A second model at the same place, such as the weapon of a player.
    public var model2 = ModelIndex.none

    /// A third model at the same place.
    public var model3 = ModelIndex.none

    /// A fourth model at the same place.
    public var model4 = ModelIndex.none

    /// Which frame of the models' animation is shown.
    public var frame: UInt16 = 0

    /// Which skin the model has, or the four colors of a beam.
    public var skin: UInt32 = 0

    /// What goes on around the entity.
    public var effects: EntityEffects = []

    /// How the entity is drawn.
    public var renderFlags: RenderFlags = []

    /// The box that stops other things, packed into 16 bits, or 31 for a model of the map.
    public var solid: UInt16 = 0

    /// The sound that the entity makes all the time.
    public var sound = SoundIndex.none

    /// What happens to the entity in this frame only.
    public var event = EntityEvent.none

    /// Creates the state from which every other one is described: nothing at the origin.
    ///
    /// - Parameter number: Which entity it is.
    public init(number: EntityNumber) {
        self.number = number
    }
}

/// Something that happens to an entity in one frame (`entity_event_t`).
///
/// ```swift
/// state.event = .footstep
/// ```
public struct EntityEvent: RawRepresentable, Sendable, Hashable, Codable {
    /// The event as id's number.
    ///
    /// One without a name does nothing.
    public let rawValue: UInt8

    /// Creates an event from id's number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    /// Nothing happens (`EV_NONE`).
    public static let none = EntityEvent(rawValue: 0)

    /// A thing to pick up is back (`EV_ITEM_RESPAWN`).
    public static let itemRespawn = EntityEvent(rawValue: 1)

    /// A player takes a step (`EV_FOOTSTEP`).
    public static let footstep = EntityEvent(rawValue: 2)

    /// A player lands softly (`EV_FALLSHORT`).
    public static let shortFall = EntityEvent(rawValue: 3)

    /// A player lands and is hurt (`EV_FALL`).
    public static let fall = EntityEvent(rawValue: 4)

    /// A player lands and is badly hurt (`EV_FALLFAR`).
    public static let farFall = EntityEvent(rawValue: 5)

    /// A player comes out of a teleporter (`EV_PLAYER_TELEPORT`).
    public static let playerTeleport = EntityEvent(rawValue: 6)

    /// Something else is suddenly at another place (`EV_OTHER_TELEPORT`).
    public static let otherTeleport = EntityEvent(rawValue: 7)
}
