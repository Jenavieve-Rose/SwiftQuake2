// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_chick.c. Don't change it by hand.

extension IronMaiden {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of an iron maiden.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.fidget, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `chick_move_fidget`, the pictures 151 to 180.
        case fidget = "chick_move_fidget"

        /// id's `chick_move_stand`, the pictures 121 to 150.
        case stand = "chick_move_stand"

        /// id's `chick_move_start_run`, the pictures 181 to 190.
        case startRun = "chick_move_start_run"

        /// id's `chick_move_run`, the pictures 191 to 200.
        case run = "chick_move_run"

        /// id's `chick_move_walk`, the pictures 191 to 200.
        case walk = "chick_move_walk"

        /// id's `chick_move_pain1`, the pictures 90 to 94.
        case pain1 = "chick_move_pain1"

        /// id's `chick_move_pain2`, the pictures 95 to 99.
        case pain2 = "chick_move_pain2"

        /// id's `chick_move_pain3`, the pictures 100 to 120.
        case pain3 = "chick_move_pain3"

        /// id's `chick_move_death2`, the pictures 60 to 82.
        case death2 = "chick_move_death2"

        /// id's `chick_move_death1`, the pictures 48 to 59.
        case death1 = "chick_move_death1"

        /// id's `chick_move_duck`, the pictures 83 to 89.
        case duck = "chick_move_duck"

        /// id's `chick_move_start_attack1`, the pictures 0 to 12.
        case startAttack1 = "chick_move_start_attack1"

        /// id's `chick_move_attack1`, the pictures 13 to 26.
        case attack1 = "chick_move_attack1"

        /// id's `chick_move_end_attack1`, the pictures 27 to 31.
        case endAttack1 = "chick_move_end_attack1"

        /// id's `chick_move_slash`, the pictures 35 to 43.
        case slash = "chick_move_slash"

        /// id's `chick_move_end_slash`, the pictures 44 to 47.
        case endSlash = "chick_move_end_slash"

        /// id's `chick_move_start_slash`, the pictures 32 to 34.
        case startSlash = "chick_move_start_slash"
    }

    /// What an iron maiden does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.moan, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `ChickMoan`.
        case moan = "ChickMoan"

        /// id's function `chick_stand`.
        case stand = "chick_stand"

        /// id's function `chick_fidget`.
        case fidget = "chick_fidget"

        /// id's function `chick_run`.
        case run = "chick_run"

        /// id's function `chick_dead`.
        case lieDead = "chick_dead"

        /// id's function `chick_duck_down`.
        case duckDown = "chick_duck_down"

        /// id's function `chick_duck_hold`.
        case duckHold = "chick_duck_hold"

        /// id's function `chick_duck_up`.
        case duckUp = "chick_duck_up"

        /// id's function `Chick_PreAttack1`.
        case windUp = "Chick_PreAttack1"

        /// id's function `chick_attack1`.
        case attack1 = "chick_attack1"

        /// id's function `ChickRocket`.
        case fireRocket = "ChickRocket"

        /// id's function `ChickReload`.
        case reload = "ChickReload"

        /// id's function `chick_rerocket`.
        case fireRocketAgain = "chick_rerocket"

        /// id's function `ChickSlash`.
        case strike = "ChickSlash"

        /// id's function `chick_reslash`.
        case slashAgain = "chick_reslash"

        /// id's function `chick_slash`.
        case slash = "chick_slash"
    }
}
