// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_flipper.c. Don't change it by hand.

extension Shark {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a barracuda shark.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `flipper_move_stand`, the pictures 41 to 41.
        case stand = "flipper_move_stand"

        /// id's `flipper_move_run_loop`, the pictures 70 to 93.
        case runLoop = "flipper_move_run_loop"

        /// id's `flipper_move_run_start`, the pictures 65 to 70.
        case runStart = "flipper_move_run_start"

        /// id's `flipper_move_walk`, the pictures 41 to 64.
        case walk = "flipper_move_walk"

        /// id's `flipper_move_start_run`, the pictures 41 to 45.
        case startRun = "flipper_move_start_run"

        /// id's `flipper_move_pain2`, the pictures 94 to 98.
        case pain2 = "flipper_move_pain2"

        /// id's `flipper_move_pain1`, the pictures 99 to 103.
        case pain1 = "flipper_move_pain1"

        /// id's `flipper_move_attack`, the pictures 0 to 19.
        case attack = "flipper_move_attack"

        /// id's `flipper_move_death`, the pictures 104 to 159.
        case death = "flipper_move_death"
    }

    /// What a barracuda shark does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.runLoop, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `flipper_run_loop`.
        case runLoop = "flipper_run_loop"

        /// id's function `flipper_run`.
        case run = "flipper_run"

        /// id's function `flipper_preattack`.
        case growl = "flipper_preattack"

        /// id's function `flipper_bite`.
        case bite = "flipper_bite"

        /// id's function `flipper_dead`.
        case lieDead = "flipper_dead"
    }
}
