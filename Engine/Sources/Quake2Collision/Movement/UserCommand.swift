// SPDX-License-Identifier: GPL-2.0-or-later
// usercmd_t of id's game/q_shared.h.

/// What a player wants to do for a short time, as it goes over the network (`usercmd_t`).
///
/// ```swift
/// var command = UserCommand()
/// command.milliseconds = 16
/// command.forward = 400
/// ```
public struct UserCommand: Sendable, Hashable {
    /// How long the command holds.
    public var milliseconds: UInt8 = 0

    /// The keys that shoot or use something, as id's bits (`BUTTON_`).
    public var buttons: UInt8 = 0

    /// Pitch, yaw and roll, where the whole circle is 65,536.
    public var angles = SIMD3<Int16>.zero

    /// How fast to walk ahead, or back if it is below zero.
    public var forward: Int16 = 0

    /// How fast to step to the right, or to the left if it is below zero.
    public var side: Int16 = 0

    /// Above zero to jump or to climb, below zero to duck or to sink.
    public var up: Int16 = 0

    /// A number that the game does something with when it changes, such as changing the weapon.
    public var impulse: UInt8 = 0

    /// How bright it is where the player stands, for the monsters.
    public var lightLevel: UInt8 = 0

    /// Creates a command that does nothing.
    public init() {}
}
