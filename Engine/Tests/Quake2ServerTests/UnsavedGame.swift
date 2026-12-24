// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2Game

/// A saved game without anything in it.
///
/// ```swift
/// let nothing = EmptySave()
/// ```
struct EmptySave: Codable, Sendable {}

/// A type that stands for the game where no test saves it.
///
/// ```swift
/// struct QuietGame: UnsavedGame { … }
/// ```
protocol UnsavedGame: GameModule where SessionSave == EmptySave, LevelSave == EmptySave {}

extension UnsavedGame {
    /// Returns nothing.
    ///
    /// - Parameters:
    ///   - isAutosave: Not looked at.
    ///   - engine: Not looked at.
    /// - Returns: An empty state.
    mutating func savedSession(isAutosave: Bool, in engine: inout some GameEngine) -> EmptySave { EmptySave() }

    /// Returns nothing.
    ///
    /// - Parameter engine: Not looked at.
    /// - Returns: An empty level.
    func savedLevel(in engine: inout some GameEngine) -> EmptySave { EmptySave() }

    /// Returns that all is well.
    ///
    /// - Parameters:
    ///   - session: Not looked at.
    ///   - playerCount: Not looked at.
    /// - Returns: `true`.
    func accepts(_ session: EmptySave, playerCount: Int) -> Bool { true }

    /// Returns that all is well.
    ///
    /// - Parameters:
    ///   - level: Not looked at.
    ///   - session: Not looked at.
    /// - Returns: `true`.
    func accepts(_ level: EmptySave, with session: EmptySave?) -> Bool { true }

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - session: Not looked at.
    ///   - engine: Not looked at.
    mutating func restore(_ session: EmptySave, in engine: inout some GameEngine) {}

    /// Does nothing.
    ///
    /// - Parameters:
    ///   - level: Not looked at.
    ///   - isReturn: Not looked at.
    ///   - engine: Not looked at.
    mutating func restore(_ level: EmptySave, isReturn: Bool, in engine: inout some GameEngine) {}
}
