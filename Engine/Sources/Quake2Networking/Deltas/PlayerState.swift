// SPDX-License-Identifier: GPL-2.0-or-later
// player_state_t of id's game/q_shared.h.
public import Quake2Collision

/// Everything that a client needs to draw what its player sees in one frame (`player_state_t`).
///
/// ```swift
/// var state = PlayerState()
/// state.fieldOfView = 90
/// state.statistics[1] = 100  // the health
/// ```
public struct PlayerState: Sendable, Hashable, Codable {
    /// How the player moves, which the client carries on by itself.
    public var movement = MovementState()

    /// Pitch, yaw and roll of the view, for when the client doesn't choose them itself.
    public var viewAngles = SIMD3<Float>.zero

    /// Where the eyes are, from the player's place.
    public var viewOffset = SIMD3<Float>.zero

    /// What is added to the view when the player is hit, lands or shoots.
    ///
    /// Only -32 to 31.75 degrees can be sent. For id's code a stronger kick came out as one the other way
    /// (bug B-5.1); here it is the strongest that fits.
    public var kickAngles = SIMD3<Float>.zero

    /// How the weapon in the hand is turned.
    public var gunAngles = SIMD3<Float>.zero

    /// Where the weapon in the hand is, from the eyes.
    public var gunOffset = SIMD3<Float>.zero

    /// The weapon in the hand.
    public var gunModel = ModelIndex.none

    /// Which frame of the weapon's animation is shown.
    public var gunFrame: UInt8 = 0

    /// The color over the whole view, red, green, blue and how much of it, each from 0 to 1.
    public var blend = SIMD4<Float>.zero

    /// How wide the view is, in whole degrees.
    public var fieldOfView: Float = 0

    /// How the view is drawn.
    public var viewFlags: ViewFlags = []

    /// The numbers of the status bar, such as the health and the ammunition (`stats`).
    public var statistics = SIMD32<Int16>.zero

    /// How many ``statistics`` there are (`MAX_STATS`).
    public static let statisticCount = 32

    /// Creates the state from which every other one is described: all zeros.
    public init() {}
}
