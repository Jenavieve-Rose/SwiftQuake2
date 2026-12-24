// SPDX-License-Identifier: GPL-2.0-or-later
// moveinfo_t of id's game/g_local.h, and STATE_ of g_func.c.
public import Quake2Networking

/// How a door, platform, button or train moves between its two places (`moveinfo_t`).
///
/// ```swift
/// world[door].mover.endOrigin = opened
/// world[door].mover.speed = 100
/// ```
public struct MoverState: Sendable, Codable {
    /// Where the mover is in its cycle.
    public enum Phase: Int32, Sendable, Codable {
        /// At the end of its way (`STATE_TOP`).
        case top

        /// Where it began (`STATE_BOTTOM`).
        case bottom

        /// On its way to the end (`STATE_UP`).
        case rising

        /// On its way back (`STATE_DOWN`).
        case falling
    }

    /// The place where it begins.
    public var startOrigin = SIMD3<Float>.zero

    /// The angles with which it begins.
    public var startAngles = SIMD3<Float>.zero

    /// The place where its way ends.
    public var endOrigin = SIMD3<Float>.zero

    /// The angles with which its way ends.
    public var endAngles = SIMD3<Float>.zero

    /// The sound of setting off.
    public var startSound = SoundIndex.none

    /// The sound on the way.
    public var middleSound = SoundIndex.none

    /// The sound of arriving.
    public var endSound = SoundIndex.none

    /// How much faster it gets, in id's units for each frame.
    public var acceleration: Float = 0

    /// How fast it goes at most.
    public var speed: Float = 0

    /// How much slower it gets before it arrives.
    public var deceleration: Float = 0

    /// How far it goes, in units or degrees.
    public var distance: Float = 0

    /// How many seconds it stays at the end, or a negative number to stay for good.
    public var wait: Float = 0

    /// Where it is in its cycle.
    public var phase = Phase.top

    /// The direction in which it goes.
    public var direction = SIMD3<Float>.zero

    /// How far it goes in this frame when it speeds up or slows down.
    public var currentSpeed: Float = 0

    /// The highest speed that a short way allows.
    public var moveSpeed: Float = 0

    /// The speed of the next frame, or 0 if it isn't settled.
    public var nextSpeed: Float = 0

    /// How far it still has to go.
    public var remainingDistance: Float = 0

    /// How far before the end it begins to slow down.
    public var decelerationDistance: Float = 0

    /// What happens when it arrives.
    public var ending: MoveEnding?

    /// Creates a mover that has nowhere to go.
    public init() {}
}
