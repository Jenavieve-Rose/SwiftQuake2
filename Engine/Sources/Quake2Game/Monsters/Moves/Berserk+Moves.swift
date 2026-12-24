// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_berserk.c. Don't change it by hand.

extension Berserk {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a berserker.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `berserk_move_stand`, the pictures 0 to 4.
        case stand = "berserk_move_stand"

        /// id's `berserk_move_stand_fidget`, the pictures 5 to 24.
        case standFidget = "berserk_move_stand_fidget"

        /// id's `berserk_move_walk`, the pictures 25 to 35.
        case walk = "berserk_move_walk"

        /// id's `berserk_move_run1`, the pictures 36 to 41.
        case run1 = "berserk_move_run1"

        /// id's `berserk_move_attack_spike`, the pictures 76 to 83.
        case attackSpike = "berserk_move_attack_spike"

        /// id's `berserk_move_attack_club`, the pictures 84 to 95.
        case attackClub = "berserk_move_attack_club"

        /// id's `berserk_move_attack_strike`, the pictures 96 to 109.
        case attackStrike = "berserk_move_attack_strike"

        /// id's `berserk_move_pain1`, the pictures 199 to 202.
        case pain1 = "berserk_move_pain1"

        /// id's `berserk_move_pain2`, the pictures 203 to 222.
        case pain2 = "berserk_move_pain2"

        /// id's `berserk_move_death1`, the pictures 223 to 235.
        case death1 = "berserk_move_death1"

        /// id's `berserk_move_death2`, the pictures 236 to 243.
        case death2 = "berserk_move_death2"
    }

    /// What a berserker does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.fidget, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `berserk_fidget`.
        case fidget = "berserk_fidget"

        /// id's function `berserk_stand`.
        case stand = "berserk_stand"

        /// id's function `berserk_swing`.
        case swing = "berserk_swing"

        /// id's function `berserk_attack_spike`.
        case attackSpike = "berserk_attack_spike"

        /// id's function `berserk_run`.
        case run = "berserk_run"

        /// id's function `berserk_attack_club`.
        case attackClub = "berserk_attack_club"

        /// id's function `berserk_strike`.
        case strike = "berserk_strike"

        /// id's function `berserk_dead`.
        case lieDead = "berserk_dead"
    }
}
