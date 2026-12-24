// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_flyer.c. Don't change it by hand.

extension Flyer {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a flyer.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `flyer_move_stand`, the pictures 13 to 57.
        case stand = "flyer_move_stand"

        /// id's `flyer_move_walk`, the pictures 13 to 57.
        case walk = "flyer_move_walk"

        /// id's `flyer_move_run`, the pictures 13 to 57.
        case run = "flyer_move_run"

        /// id's `flyer_move_start`, the pictures 0 to 5.
        case start = "flyer_move_start"

        /// id's `flyer_move_stop`, the pictures 6 to 12.
        case stop = "flyer_move_stop"

        /// id's `flyer_move_rollright`, the pictures 119 to 127.
        case rollRight = "flyer_move_rollright"

        /// id's `flyer_move_rollleft`, the pictures 110 to 118.
        case rollLeft = "flyer_move_rollleft"

        /// id's `flyer_move_pain3`, the pictures 147 to 150.
        case pain3 = "flyer_move_pain3"

        /// id's `flyer_move_pain2`, the pictures 143 to 146.
        case pain2 = "flyer_move_pain2"

        /// id's `flyer_move_pain1`, the pictures 134 to 142.
        case pain1 = "flyer_move_pain1"

        /// id's `flyer_move_defense`, the pictures 128 to 133.
        case defense = "flyer_move_defense"

        /// id's `flyer_move_bankright`, the pictures 103 to 109.
        case bankRight = "flyer_move_bankright"

        /// id's `flyer_move_bankleft`, the pictures 96 to 102.
        case bankLeft = "flyer_move_bankleft"

        /// id's `flyer_move_attack2`, the pictures 79 to 95.
        case attack2 = "flyer_move_attack2"

        /// id's `flyer_move_start_melee`, the pictures 58 to 63.
        case startMelee = "flyer_move_start_melee"

        /// id's `flyer_move_end_melee`, the pictures 76 to 78.
        case endMelee = "flyer_move_end_melee"

        /// id's `flyer_move_loop_melee`, the pictures 64 to 75.
        case loopMelee = "flyer_move_loop_melee"
    }

    /// What a flyer does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.nextMove, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `flyer_nextmove`.
        case nextMove = "flyer_nextmove"

        /// id's function `flyer_run`.
        case run = "flyer_run"

        /// id's function `flyer_fireleft`.
        case fireLeft = "flyer_fireleft"

        /// id's function `flyer_fireright`.
        case fireRight = "flyer_fireright"

        /// id's function `flyer_pop_blades`.
        case popBlades = "flyer_pop_blades"

        /// id's function `flyer_loop_melee`.
        case loopMelee = "flyer_loop_melee"

        /// id's function `flyer_slash_left`.
        case slashLeft = "flyer_slash_left"

        /// id's function `flyer_slash_right`.
        case slashRight = "flyer_slash_right"

        /// id's function `flyer_check_melee`.
        case checkMelee = "flyer_check_melee"
    }

    /// The pictures of a flyer that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attak204 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attak204`.
        static let attak204: UInt16 = 82

        /// id's `FRAME_attak207`.
        static let attak207: UInt16 = 85

        /// id's `FRAME_attak210`.
        static let attak210: UInt16 = 88
    }
}
