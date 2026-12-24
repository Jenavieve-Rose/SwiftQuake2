// SPDX-License-Identifier: GPL-2.0-or-later
// mframe_t and mmove_t of id's game/g_local.h.

/// A sequence of pictures that a monster goes through, with what it does in each (`mmove_t`).
///
/// The tables are in `Moves`, one file for each monster, and are made from id's by `Reference/monster-tables.py`.
///
/// ```swift
/// let walk = MonsterMove<Berserk.Act>(0...1, [.walk(9.1), .walk(6.3, then: .swing)], ending: .run)
/// ```
public struct MonsterMove<Act: Sendable>: Sendable {
    /// The numbers of its pictures in the model (`firstframe` and `lastframe`).
    public let frames: ClosedRange<UInt16>

    /// What the monster does in each picture, one step for each at least.
    public let steps: [MonsterStep<Act>]

    /// What it does when it has shown the last picture, or `nil` to begin again (`endfunc`).
    public let ending: Act?

    /// Creates a move.
    ///
    /// - Parameters:
    ///   - frames: The numbers of its pictures.
    ///   - steps: What the monster does in each picture. A step can stand for several pictures in a row.
    ///   - ending: What it does at the end, or `nil` to begin again.
    public init(_ frames: ClosedRange<UInt16>, _ steps: [MonsterStep<Act>], ending: Act? = nil) {
        self.frames = frames
        self.steps = steps.flatMap { Array(repeating: $0, count: $0.pictureCount) }
        self.ending = ending
        assert(self.steps.count >= frames.count, "a move has fewer steps than pictures")
    }
}

/// What a monster does in one picture of a move (`mframe_t`).
///
/// ```swift
/// let step = MonsterStep<Berserk.Act>.charge(0, then: .swing)
/// ```
public struct MonsterStep<Act: Sendable>: Sendable {
    /// How a monster steps.
    ///
    /// ```swift
    /// if step.gait == .run { … }
    /// ```
    public enum Gait: Sendable {
        /// It doesn't step or look (no function).
        case none

        /// It stands and looks for players (`ai_stand`).
        case stand

        /// It walks its beat and looks for players (`ai_walk`).
        case walk

        /// It goes for its enemy (`ai_run`).
        case run

        /// It turns to its enemy and steps ahead (`ai_charge`).
        case charge

        /// It steps ahead (`ai_move`).
        case move

        /// It turns to where it wants to look (`ai_turn`).
        case turn
    }

    /// How it steps (`aifunc`).
    public let gait: Gait

    /// How far, before the monster's ``MonsterState/scale`` (`dist`).
    public let distance: Float

    /// What else it does (`thinkfunc`).
    public let act: Act?

    /// For how many pictures in a row the step stands.
    let pictureCount: Int

    /// Returns a picture in which the monster only does something.
    ///
    /// - Parameters:
    ///   - act: What it does.
    ///   - count: How many such pictures follow each other.
    /// - Returns: The step.
    public static func pause(then act: Act? = nil, times count: Int = 1) -> Self {
        Self(gait: .none, distance: 0, act: act, pictureCount: count)
    }

    /// Returns a picture in which the monster stands (`ai_stand`).
    ///
    /// - Parameters:
    ///   - distance: How far it steps.
    ///   - act: What else it does.
    ///   - count: How many such pictures follow each other.
    /// - Returns: The step.
    public static func stand(_ distance: Float = 0, then act: Act? = nil, times count: Int = 1) -> Self {
        Self(gait: .stand, distance: distance, act: act, pictureCount: count)
    }

    /// Returns a picture in which the monster walks (`ai_walk`).
    ///
    /// - Parameters:
    ///   - distance: How far it steps.
    ///   - act: What else it does.
    ///   - count: How many such pictures follow each other.
    /// - Returns: The step.
    public static func walk(_ distance: Float = 0, then act: Act? = nil, times count: Int = 1) -> Self {
        Self(gait: .walk, distance: distance, act: act, pictureCount: count)
    }

    /// Returns a picture in which the monster runs (`ai_run`).
    ///
    /// - Parameters:
    ///   - distance: How far it steps.
    ///   - act: What else it does.
    ///   - count: How many such pictures follow each other.
    /// - Returns: The step.
    public static func run(_ distance: Float = 0, then act: Act? = nil, times count: Int = 1) -> Self {
        Self(gait: .run, distance: distance, act: act, pictureCount: count)
    }

    /// Returns a picture in which the monster faces its enemy (`ai_charge`).
    ///
    /// - Parameters:
    ///   - distance: How far it steps.
    ///   - act: What else it does.
    ///   - count: How many such pictures follow each other.
    /// - Returns: The step.
    public static func charge(_ distance: Float = 0, then act: Act? = nil, times count: Int = 1) -> Self {
        Self(gait: .charge, distance: distance, act: act, pictureCount: count)
    }

    /// Returns a picture in which the monster steps without looking (`ai_move`).
    ///
    /// - Parameters:
    ///   - distance: How far it steps.
    ///   - act: What else it does.
    ///   - count: How many such pictures follow each other.
    /// - Returns: The step.
    public static func move(_ distance: Float = 0, then act: Act? = nil, times count: Int = 1) -> Self {
        Self(gait: .move, distance: distance, act: act, pictureCount: count)
    }

    /// Returns a picture in which the monster turns (`ai_turn`).
    ///
    /// - Parameters:
    ///   - distance: How far it steps.
    ///   - act: What else it does.
    ///   - count: How many such pictures follow each other.
    /// - Returns: The step.
    public static func turn(_ distance: Float = 0, then act: Act? = nil, times count: Int = 1) -> Self {
        Self(gait: .turn, distance: distance, act: act, pictureCount: count)
    }
}
