// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_brain.c. Don't change it by hand.

extension Brain {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a brain.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `brain_move_stand`, the pictures 162 to 191.
        case stand = "brain_move_stand"

        /// id's `brain_move_idle`, the pictures 192 to 221.
        case idle = "brain_move_idle"

        /// id's `brain_move_walk1`, the pictures 0 to 10.
        case walk1 = "brain_move_walk1"

        /// id's `brain_move_defense`, the pictures 154 to 161.
        case defense = "brain_move_defense"

        /// id's `brain_move_pain3`, the pictures 117 to 122.
        case pain3 = "brain_move_pain3"

        /// id's `brain_move_pain2`, the pictures 109 to 116.
        case pain2 = "brain_move_pain2"

        /// id's `brain_move_pain1`, the pictures 88 to 108.
        case pain1 = "brain_move_pain1"

        /// id's `brain_move_duck`, the pictures 146 to 153.
        case duck = "brain_move_duck"

        /// id's `brain_move_death2`, the pictures 141 to 145.
        case death2 = "brain_move_death2"

        /// id's `brain_move_death1`, the pictures 123 to 140.
        case death1 = "brain_move_death1"

        /// id's `brain_move_attack1`, the pictures 53 to 70.
        case attack1 = "brain_move_attack1"

        /// id's `brain_move_attack2`, the pictures 71 to 87.
        case attack2 = "brain_move_attack2"

        /// id's `brain_move_run`, the pictures 0 to 10.
        case run = "brain_move_run"
    }

    /// What a brain does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.stand, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `brain_stand`.
        case stand = "brain_stand"

        /// id's function `brain_run`.
        case run = "brain_run"

        /// id's function `brain_duck_down`.
        case duckDown = "brain_duck_down"

        /// id's function `brain_duck_hold`.
        case duckHold = "brain_duck_hold"

        /// id's function `brain_duck_up`.
        case duckUp = "brain_duck_up"

        /// id's function `brain_dead`.
        case lieDead = "brain_dead"

        /// id's function `brain_swing_right`.
        case swingRight = "brain_swing_right"

        /// id's function `brain_hit_right`.
        case hitRight = "brain_hit_right"

        /// id's function `brain_swing_left`.
        case swingLeft = "brain_swing_left"

        /// id's function `brain_hit_left`.
        case hitLeft = "brain_hit_left"

        /// id's function `brain_chest_open`.
        case chestOpen = "brain_chest_open"

        /// id's function `brain_tentacle_attack`.
        case tentacleAttack = "brain_tentacle_attack"

        /// id's function `brain_chest_closed`.
        case chestClosed = "brain_chest_closed"
    }
}
