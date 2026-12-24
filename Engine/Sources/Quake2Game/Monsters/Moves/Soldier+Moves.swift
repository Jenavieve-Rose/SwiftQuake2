// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_soldier.c. Don't change it by hand.

extension Soldier {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1.2

    /// A move of a guard.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand1, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `soldier_move_stand1`, the pictures 146 to 175.
        case stand1 = "soldier_move_stand1"

        /// id's `soldier_move_stand3`, the pictures 176 to 214.
        case stand3 = "soldier_move_stand3"

        /// id's `soldier_move_walk1`, the pictures 215 to 247.
        case walk1 = "soldier_move_walk1"

        /// id's `soldier_move_walk2`, the pictures 256 to 265.
        case walk2 = "soldier_move_walk2"

        /// id's `soldier_move_start_run`, the pictures 97 to 98.
        case startRun = "soldier_move_start_run"

        /// id's `soldier_move_run`, the pictures 99 to 104.
        case run = "soldier_move_run"

        /// id's `soldier_move_pain1`, the pictures 50 to 54.
        case pain1 = "soldier_move_pain1"

        /// id's `soldier_move_pain2`, the pictures 55 to 61.
        case pain2 = "soldier_move_pain2"

        /// id's `soldier_move_pain3`, the pictures 62 to 79.
        case pain3 = "soldier_move_pain3"

        /// id's `soldier_move_pain4`, the pictures 80 to 96.
        case pain4 = "soldier_move_pain4"

        /// id's `soldier_move_attack1`, the pictures 0 to 11.
        case attack1 = "soldier_move_attack1"

        /// id's `soldier_move_attack2`, the pictures 12 to 29.
        case attack2 = "soldier_move_attack2"

        /// id's `soldier_move_attack3`, the pictures 30 to 38.
        case attack3 = "soldier_move_attack3"

        /// id's `soldier_move_attack4`, the pictures 39 to 44.
        case attack4 = "soldier_move_attack4"

        /// id's `soldier_move_attack6`, the pictures 109 to 122.
        case attack6 = "soldier_move_attack6"

        /// id's `soldier_move_duck`, the pictures 45 to 49.
        case duck = "soldier_move_duck"

        /// id's `soldier_move_death1`, the pictures 272 to 307.
        case death1 = "soldier_move_death1"

        /// id's `soldier_move_death2`, the pictures 308 to 342.
        case death2 = "soldier_move_death2"

        /// id's `soldier_move_death3`, the pictures 343 to 387.
        case death3 = "soldier_move_death3"

        /// id's `soldier_move_death4`, the pictures 388 to 440.
        case death4 = "soldier_move_death4"

        /// id's `soldier_move_death5`, the pictures 441 to 464.
        case death5 = "soldier_move_death5"

        /// id's `soldier_move_death6`, the pictures 465 to 474.
        case death6 = "soldier_move_death6"
    }

    /// What a guard does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.idle, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `soldier_idle`.
        case idle = "soldier_idle"

        /// id's function `soldier_stand`.
        case stand = "soldier_stand"

        /// id's function `soldier_cock`.
        case cock = "soldier_cock"

        /// id's function `soldier_walk1_random`.
        case walk1Random = "soldier_walk1_random"

        /// id's function `soldier_run`.
        case run = "soldier_run"

        /// id's function `soldier_fire1`.
        case fire1 = "soldier_fire1"

        /// id's function `soldier_attack1_refire1`.
        case attack1Refire1 = "soldier_attack1_refire1"

        /// id's function `soldier_attack1_refire2`.
        case attack1Refire2 = "soldier_attack1_refire2"

        /// id's function `soldier_fire2`.
        case fire2 = "soldier_fire2"

        /// id's function `soldier_attack2_refire1`.
        case attack2Refire1 = "soldier_attack2_refire1"

        /// id's function `soldier_attack2_refire2`.
        case attack2Refire2 = "soldier_attack2_refire2"

        /// id's function `soldier_fire3`.
        case fire3 = "soldier_fire3"

        /// id's function `soldier_attack3_refire`.
        case attack3Refire = "soldier_attack3_refire"

        /// id's function `soldier_duck_up`.
        case duckUp = "soldier_duck_up"

        /// id's function `soldier_fire4`.
        case fire4 = "soldier_fire4"

        /// id's function `soldier_fire8`.
        case fire8 = "soldier_fire8"

        /// id's function `soldier_attack6_refire`.
        case attack6Refire = "soldier_attack6_refire"

        /// id's function `soldier_duck_down`.
        case duckDown = "soldier_duck_down"

        /// id's function `soldier_duck_hold`.
        case duckHold = "soldier_duck_hold"

        /// id's function `soldier_fire6`.
        case fire6 = "soldier_fire6"

        /// id's function `soldier_fire7`.
        case fire7 = "soldier_fire7"

        /// id's function `soldier_dead`.
        case lieDead = "soldier_dead"
    }

    /// The pictures of a guard that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attak102 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attak102`.
        static let attak102: UInt16 = 1

        /// id's `FRAME_attak110`.
        static let attak110: UInt16 = 9

        /// id's `FRAME_attak204`.
        static let attak204: UInt16 = 15

        /// id's `FRAME_attak216`.
        static let attak216: UInt16 = 27

        /// id's `FRAME_attak303`.
        static let attak303: UInt16 = 32

        /// id's `FRAME_runs03`.
        static let runs03: UInt16 = 111

        /// id's `FRAME_stand322`.
        static let stand322: UInt16 = 197

        /// id's `FRAME_walk101`.
        static let walk101: UInt16 = 215
    }
}
