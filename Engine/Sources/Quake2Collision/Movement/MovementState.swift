// SPDX-License-Identifier: GPL-2.0-or-later
// pmtype_t, PMF_ and pmove_state_t of id's game/q_shared.h.

/// What the server and a player's own machine must agree on about how the player moves (`pmove_state_t`).
///
/// The server sends it, and the player's machine carries it on until the next one comes. So it holds only whole
/// numbers, which arrive as they were sent.
///
/// ```swift
/// var state = MovementState()
/// state.origin = SIMD3(1024, -512, 193)  // 128, -64 and 24.125 units
/// state.gravity = 800
/// ```
public struct MovementState: Sendable, Hashable, Codable {
    /// How the player moves (`pmtype_t`).
    public enum Kind: UInt8, Sendable, Codable {
        /// Walks, jumps and swims.
        case normal = 0

        /// Flies through everything.
        case spectator = 1

        /// Lies dead, and only falls and slides.
        case dead = 2

        /// Was blown to pieces: like ``dead``, with a smaller box.
        case gib = 3

        /// Stands still, as between two maps.
        case frozen = 4

        /// Whether the player's own commands no longer count.
        var isHelpless: Bool {
            rawValue >= Kind.dead.rawValue
        }
    }

    /// What else there is to know about the player (`PMF_`).
    public struct Flags: OptionSet, Sendable, Hashable, Codable {
        /// The flags as id's bits.
        public let rawValue: UInt8

        /// Creates a set from id's bits.
        ///
        /// - Parameter rawValue: The bits.
        public init(rawValue: UInt8) {
            self.rawValue = rawValue
        }

        /// The player ducks (`PMF_DUCKED`).
        public static let ducked = Flags(rawValue: 1)

        /// The jump key is still down from the last jump (`PMF_JUMP_HELD`).
        public static let jumpHeld = Flags(rawValue: 2)

        /// The player stands on something (`PMF_ON_GROUND`).
        public static let onGround = Flags(rawValue: 4)

        /// ``MovementState/timer`` counts a jump out of the water (`PMF_TIME_WATERJUMP`).
        public static let leavingWater = Flags(rawValue: 8)

        /// ``MovementState/timer`` counts the time after a landing, in which one can't jump (`PMF_TIME_LAND`).
        public static let landed = Flags(rawValue: 16)

        /// ``MovementState/timer`` counts the time after a teleporter, in which one can't move (`PMF_TIME_TELEPORT`).
        public static let teleported = Flags(rawValue: 32)

        /// Something else moves the player, as a grapple does, so nothing is to be predicted (`PMF_NO_PREDICTION`).
        public static let notPredicted = Flags(rawValue: 64)

        /// The flags that say what the timer counts.
        static let timed: Flags = [.leavingWater, .landed, .teleported]
    }

    /// How the player moves.
    public var kind = Kind.normal

    /// The place, in eighths of a unit.
    public var origin = SIMD3<Int16>.zero

    /// The speed along each axis, in eighths of a unit for each second.
    ///
    /// A player who is thrown at 4,096 units a second or more gets another speed, because the number starts again
    /// from below. Maps of the retail game count on it (bug B-4.7).
    public var velocity = SIMD3<Int16>.zero

    /// What is special about the player.
    public var flags: Flags = []

    /// How long the flag that has to do with time still counts, in units of 8 ms (`pm_time`).
    public var timer: UInt8 = 0

    /// How fast the speed downwards grows, in units a second for each second.
    public var gravity: Int16 = 0

    /// What is added to a command's angles, so that the game can turn the player (`delta_angles`).
    public var angleOffsets = SIMD3<Int16>.zero

    /// Creates the state of a player at the origin, without gravity.
    public init() {}
}
