// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_boss32.c. Don't change it by hand.

extension Makron {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of the Makron.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `makron_move_stand`, the pictures 414 to 473.
        case stand = "makron_move_stand"

        /// id's `makron_move_run`, the pictures 477 to 486.
        case run = "makron_move_run"

        /// id's `makron_move_walk`, the pictures 477 to 486.
        case walk = "makron_move_walk"

        /// id's `makron_move_pain6`, the pictures 387 to 413.
        case pain6 = "makron_move_pain6"

        /// id's `makron_move_pain5`, the pictures 383 to 386.
        case pain5 = "makron_move_pain5"

        /// id's `makron_move_pain4`, the pictures 379 to 382.
        case pain4 = "makron_move_pain4"

        /// id's `makron_move_death2`, the pictures 251 to 345.
        case death2 = "makron_move_death2"

        /// id's `makron_move_death3`, the pictures 346 to 365.
        case death3 = "makron_move_death3"

        /// id's `makron_move_sight`, the pictures 188 to 200.
        case sight = "makron_move_sight"

        /// id's `makron_move_attack3`, the pictures 201 to 208.
        case attack3 = "makron_move_attack3"

        /// id's `makron_move_attack4`, the pictures 209 to 234.
        case attack4 = "makron_move_attack4"

        /// id's `makron_move_attack5`, the pictures 235 to 250.
        case attack5 = "makron_move_attack5"
    }

    /// What the Makron does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.stepLeft, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `makron_step_left`.
        case stepLeft = "makron_step_left"

        /// id's function `makron_step_right`.
        case stepRight = "makron_step_right"

        /// id's function `makron_popup`.
        case popUp = "makron_popup"

        /// id's function `makron_taunt`.
        case taunt = "makron_taunt"

        /// id's function `makron_run`.
        case run = "makron_run"

        /// id's function `makron_hit`.
        case breathe = "makron_hit"

        /// id's function `makron_brainsplorch`.
        case splatter = "makron_brainsplorch"

        /// id's function `makron_dead`.
        case lieDead = "makron_dead"

        /// id's function `makronBFG`.
        case fireBFG = "makronBFG"

        /// id's function `MakronHyperblaster`.
        case fireHyperblaster = "MakronHyperblaster"

        /// id's function `makron_prerailgun`.
        case aimRailgun = "makron_prerailgun"

        /// id's function `MakronSaveloc`.
        case rememberTarget = "MakronSaveloc"

        /// id's function `MakronRailgun`.
        case fireRailgun = "MakronRailgun"
    }

    /// The pictures of the Makron that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attak405 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attak405`.
        static let attak405: UInt16 = 213

        /// id's `FRAME_attak413`.
        static let attak413: UInt16 = 221

        /// id's `FRAME_attak421`.
        static let attak421: UInt16 = 229
    }
}
