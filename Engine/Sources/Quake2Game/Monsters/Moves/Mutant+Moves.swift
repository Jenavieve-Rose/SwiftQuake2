// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_mutant.c. Don't change it by hand.

extension Mutant {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a mutant.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `mutant_move_stand`, the pictures 62 to 112.
        case stand = "mutant_move_stand"

        /// id's `mutant_move_idle`, the pictures 113 to 125.
        case idle = "mutant_move_idle"

        /// id's `mutant_move_walk`, the pictures 130 to 141.
        case walk = "mutant_move_walk"

        /// id's `mutant_move_start_walk`, the pictures 126 to 129.
        case startWalk = "mutant_move_start_walk"

        /// id's `mutant_move_run`, the pictures 56 to 61.
        case run = "mutant_move_run"

        /// id's `mutant_move_attack`, the pictures 8 to 14.
        case attack = "mutant_move_attack"

        /// id's `mutant_move_jump`, the pictures 0 to 7.
        case jump = "mutant_move_jump"

        /// id's `mutant_move_pain1`, the pictures 34 to 38.
        case pain1 = "mutant_move_pain1"

        /// id's `mutant_move_pain2`, the pictures 39 to 44.
        case pain2 = "mutant_move_pain2"

        /// id's `mutant_move_pain3`, the pictures 45 to 55.
        case pain3 = "mutant_move_pain3"

        /// id's `mutant_move_death1`, the pictures 15 to 23.
        case death1 = "mutant_move_death1"

        /// id's `mutant_move_death2`, the pictures 24 to 33.
        case death2 = "mutant_move_death2"
    }

    /// What a mutant does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.idleLoop, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `mutant_idle_loop`.
        case idleLoop = "mutant_idle_loop"

        /// id's function `mutant_stand`.
        case stand = "mutant_stand"

        /// id's function `mutant_walk_loop`.
        case walkLoop = "mutant_walk_loop"

        /// id's function `mutant_step`.
        case step = "mutant_step"

        /// id's function `mutant_hit_left`.
        case hitLeft = "mutant_hit_left"

        /// id's function `mutant_hit_right`.
        case hitRight = "mutant_hit_right"

        /// id's function `mutant_check_refire`.
        case checkRefire = "mutant_check_refire"

        /// id's function `mutant_run`.
        case run = "mutant_run"

        /// id's function `mutant_jump_takeoff`.
        case jumpTakeOff = "mutant_jump_takeoff"

        /// id's function `mutant_check_landing`.
        case checkLanding = "mutant_check_landing"

        /// id's function `mutant_dead`.
        case lieDead = "mutant_dead"
    }

    /// The pictures of a mutant that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attack02 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attack02`.
        static let attack02: UInt16 = 1

        /// id's `FRAME_attack05`.
        static let attack05: UInt16 = 4

        /// id's `FRAME_attack09`.
        static let attack09: UInt16 = 8

        /// id's `FRAME_stand155`.
        static let stand155: UInt16 = 116
    }
}
