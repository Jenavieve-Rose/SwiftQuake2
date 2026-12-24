// SPDX-License-Identifier: GPL-2.0-or-later
// The fields of gclient_s in id's game/g_local.h from which a player's view and animation are made.

/// What shakes, turns and colours a player's view, as the game remembers it between frames.
///
/// Hits, falls and shots leave their marks here, and the end of each server frame makes the ``PlayerState`` of them.
///
/// ```swift
/// world[player: number]?.view.kickAngles.x = -3
/// ```
public struct PlayerViewState: Sendable, Hashable, Codable {
    /// How far a shot turns the view (`kick_angles`).
    public var kickAngles = SIMD3<Float>.zero

    /// How far a shot moves the view (`kick_origin`).
    public var kickOrigin = SIMD3<Float>.zero

    /// How far a hit rolls the view (`v_dmg_roll`).
    public var damageRoll: Float = 0

    /// How far a hit pitches the view (`v_dmg_pitch`).
    public var damagePitch: Float = 0

    /// When the marks of the last hit are gone (`v_dmg_time`).
    public var damageEnd: Float = 0

    /// When the view is back up after a fall (`fall_time`).
    public var fallEnd: Float = 0

    /// How far a fall lowers the view (`fall_value`).
    public var fallDepth: Float = 0

    /// How strongly the last hits colour the view (`damage_alpha`).
    public var damageAlpha: Float = 0

    /// The colour of the last hits: red for blood, green for power armour, white for armour (`damage_blend`).
    public var damageColor = SIMD3<Float>.zero

    /// How far the player has walked, in half steps, which goes on where it was after a jump (`bobtime`).
    public var bobTime: Float = 0

    /// How far the bobbing went on in the last frame, which goes on in the air (`bobmove`).
    ///
    /// id's code keeps one number for all players, so that a player in the air bobs like whoever came before.
    public var bobStep: Float = 0

    /// The view angles of the frame before (`oldviewangles`).
    public var oldAngles = SIMD3<Float>.zero

    /// Creates a view that nothing disturbs.
    public init() {}
}

/// How important an animation of a player's body is, so that a lesser one doesn't interrupt it (`ANIM_`).
///
/// ```swift
/// if record.animation.priority < .wave { startGesture() }
/// ```
public enum AnimationPriority: Int32, Sendable, Comparable, Codable {
    /// Standing or running (`ANIM_BASIC`).
    case basic = 0

    /// A gesture (`ANIM_WAVE`).
    case wave = 1

    /// A jump (`ANIM_JUMP`).
    case jump = 2

    /// A hit (`ANIM_PAIN`).
    case pain = 3

    /// A shot (`ANIM_ATTACK`).
    case attack = 4

    /// Dying (`ANIM_DEATH`).
    case death = 5

    /// An animation that runs backwards, as for changing the weapon (`ANIM_REVERSE`).
    case reverse = 6

    /// Returns whether one animation gives way to another.
    ///
    /// - Parameters:
    ///   - left: The one.
    ///   - right: The other.
    /// - Returns: `true` if the second is more important.
    public static func < (left: AnimationPriority, right: AnimationPriority) -> Bool {
        left.rawValue < right.rawValue
    }
}

/// The animation of a player's body that is running (`anim_end` and the others).
///
/// The frame that is shown is in the entity's state; this says where the animation ends and what may interrupt it.
///
/// ```swift
/// world[player: number]?.animation = PlayerAnimation(until: 71, .death)
/// ```
public struct PlayerAnimation: Sendable, Hashable, Codable {
    /// The last frame of it, or the first one if it runs backwards (`anim_end`).
    public var end: Int32

    /// How important it is (`anim_priority`).
    public var priority: AnimationPriority

    /// Whether the player ducked when it began (`anim_duck`).
    public var isDucking = false

    /// Whether the player ran when it began (`anim_run`).
    public var isRunning = false

    /// Creates an animation of a player who stands upright.
    ///
    /// - Parameters:
    ///   - end: The last frame of it.
    ///   - priority: How important it is.
    public init(until end: Int32 = 0, _ priority: AnimationPriority = .basic) {
        self.end = end
        self.priority = priority
    }
}

/// What covers a player's screen (`showscores`, `showinventory` and `showhelp`).
///
/// More than one can be on, and then the status bar's numbers say which one is seen.
///
/// ```swift
/// world[player: number]?.panels = .scores
/// ```
public struct PlayerPanels: OptionSet, Sendable, Hashable, Codable {
    /// The panels as bits, which only the port uses.
    public let rawValue: UInt8

    /// Creates a set of panels.
    ///
    /// - Parameter rawValue: The bits.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    /// The scoreboard (`showscores`).
    public static let scores = PlayerPanels(rawValue: 1)

    /// The list of what the player carries (`showinventory`).
    public static let inventory = PlayerPanels(rawValue: 2)

    /// The mission computer (`showhelp`).
    public static let help = PlayerPanels(rawValue: 4)
}
