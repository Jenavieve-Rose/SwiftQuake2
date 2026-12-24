// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_actor.c. Don't change it by hand.

extension StageActor {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of an actor.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `actor_move_stand`, the pictures 128 to 167.
        case stand = "actor_move_stand"

        /// id's `actor_move_walk`, the pictures 251 to 258.
        case walk = "actor_move_walk"

        /// id's `actor_move_run`, the pictures 93 to 98.
        case run = "actor_move_run"

        /// id's `actor_move_pain1`, the pictures 74 to 76.
        case pain1 = "actor_move_pain1"

        /// id's `actor_move_pain2`, the pictures 77 to 79.
        case pain2 = "actor_move_pain2"

        /// id's `actor_move_pain3`, the pictures 80 to 82.
        case pain3 = "actor_move_pain3"

        /// id's `actor_move_flipoff`, the pictures 39 to 52.
        case flipoff = "actor_move_flipoff"

        /// id's `actor_move_taunt`, the pictures 234 to 250.
        case taunt = "actor_move_taunt"

        /// id's `actor_move_death1`, the pictures 4 to 10.
        case death1 = "actor_move_death1"

        /// id's `actor_move_death2`, the pictures 11 to 23.
        case death2 = "actor_move_death2"

        /// id's `actor_move_attack`, the pictures 0 to 3.
        case attack = "actor_move_attack"
    }

    /// What an actor does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.run, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `actor_run`.
        case run = "actor_run"

        /// id's function `actor_dead`.
        case lieDead = "actor_dead"

        /// id's function `actor_fire`.
        case fire = "actor_fire"
    }
}
