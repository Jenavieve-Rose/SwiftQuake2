// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_float.c. Don't change it by hand.

extension Technician {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a technician.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand1, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `floater_move_stand1`, the pictures 144 to 195.
        case stand1 = "floater_move_stand1"

        /// id's `floater_move_stand2`, the pictures 196 to 247.
        case stand2 = "floater_move_stand2"

        /// id's `floater_move_attack1`, the pictures 31 to 44.
        case attack1 = "floater_move_attack1"

        /// id's `floater_move_attack2`, the pictures 45 to 69.
        case attack2 = "floater_move_attack2"

        /// id's `floater_move_attack3`, the pictures 70 to 103.
        case attack3 = "floater_move_attack3"

        /// id's `floater_move_death`, the pictures 104 to 116.
        case death = "floater_move_death"

        /// id's `floater_move_pain1`, the pictures 117 to 123.
        case pain1 = "floater_move_pain1"

        /// id's `floater_move_pain2`, the pictures 124 to 131.
        case pain2 = "floater_move_pain2"

        /// id's `floater_move_pain3`, the pictures 132 to 143.
        case pain3 = "floater_move_pain3"

        /// id's `floater_move_walk`, the pictures 144 to 195.
        case walk = "floater_move_walk"

        /// id's `floater_move_run`, the pictures 144 to 195.
        case run = "floater_move_run"
    }

    /// What a technician does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.fireBlaster, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `floater_fire_blaster`.
        case fireBlaster = "floater_fire_blaster"

        /// id's function `floater_run`.
        case run = "floater_run"

        /// id's function `floater_wham`.
        case wham = "floater_wham"

        /// id's function `floater_zap`.
        case zap = "floater_zap"

        /// id's function `floater_dead`.
        case lieDead = "floater_dead"
    }

    /// The pictures of a technician that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attak104 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attak104`.
        static let attak104: UInt16 = 34

        /// id's `FRAME_attak107`.
        static let attak107: UInt16 = 37
    }
}
