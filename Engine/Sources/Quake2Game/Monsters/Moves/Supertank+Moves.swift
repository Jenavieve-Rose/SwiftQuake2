// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_supertank.c. Don't change it by hand.

extension Supertank {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a supertank.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `supertank_move_stand`, the pictures 194 to 253.
        case stand = "supertank_move_stand"

        /// id's `supertank_move_run`, the pictures 128 to 145.
        case run = "supertank_move_run"

        /// id's `supertank_move_forward`, the pictures 128 to 145.
        case forward = "supertank_move_forward"

        /// id's `supertank_move_turn_right`, the pictures 176 to 193.
        case turnRight = "supertank_move_turn_right"

        /// id's `supertank_move_turn_left`, the pictures 146 to 163.
        case turnLeft = "supertank_move_turn_left"

        /// id's `supertank_move_pain3`, the pictures 172 to 175.
        case pain3 = "supertank_move_pain3"

        /// id's `supertank_move_pain2`, the pictures 168 to 171.
        case pain2 = "supertank_move_pain2"

        /// id's `supertank_move_pain1`, the pictures 164 to 167.
        case pain1 = "supertank_move_pain1"

        /// id's `supertank_move_death`, the pictures 98 to 121.
        case death = "supertank_move_death"

        /// id's `supertank_move_backward`, the pictures 80 to 97.
        case backward = "supertank_move_backward"

        /// id's `supertank_move_attack4`, the pictures 74 to 79.
        case attack4 = "supertank_move_attack4"

        /// id's `supertank_move_attack3`, the pictures 47 to 73.
        case attack3 = "supertank_move_attack3"

        /// id's `supertank_move_attack2`, the pictures 20 to 46.
        case attack2 = "supertank_move_attack2"

        /// id's `supertank_move_attack1`, the pictures 0 to 5.
        case attack1 = "supertank_move_attack1"

        /// id's `supertank_move_end_attack1`, the pictures 6 to 19.
        case endAttack1 = "supertank_move_end_attack1"
    }

    /// What a supertank does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.treadSound, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `TreadSound`.
        case treadSound = "TreadSound"

        /// id's function `supertank_run`.
        case run = "supertank_run"

        /// id's function `BossExplode`.
        case explode = "BossExplode"

        /// id's function `supertank_dead`.
        case lieDead = "supertank_dead"

        /// id's function `supertankRocket`.
        case fireRocket = "supertankRocket"

        /// id's function `supertankMachineGun`.
        case fireMachineGun = "supertankMachineGun"

        /// id's function `supertank_reattack1`.
        case reattack1 = "supertank_reattack1"
    }

    /// The pictures of a supertank that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attak11 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attak1_1`.
        static let attak11: UInt16 = 0

        /// id's `FRAME_attak2_1`.
        static let attak21: UInt16 = 20

        /// id's `FRAME_attak2_8`.
        static let attak28: UInt16 = 27

        /// id's `FRAME_attak2_11`.
        static let attak211: UInt16 = 30

        /// id's `FRAME_attak2_14`.
        static let attak214: UInt16 = 33
    }
}
