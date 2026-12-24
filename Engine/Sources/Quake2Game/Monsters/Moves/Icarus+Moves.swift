// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_hover.c. Don't change it by hand.

extension Icarus {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of an icarus.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `hover_move_stand`, the pictures 0 to 29.
        case stand = "hover_move_stand"

        /// id's `hover_move_stop1`, the pictures 65 to 73.
        case stop1 = "hover_move_stop1"

        /// id's `hover_move_stop2`, the pictures 74 to 81.
        case stop2 = "hover_move_stop2"

        /// id's `hover_move_takeoff`, the pictures 82 to 111.
        case takeOff = "hover_move_takeoff"

        /// id's `hover_move_pain3`, the pictures 153 to 161.
        case pain3 = "hover_move_pain3"

        /// id's `hover_move_pain2`, the pictures 141 to 152.
        case pain2 = "hover_move_pain2"

        /// id's `hover_move_pain1`, the pictures 113 to 140.
        case pain1 = "hover_move_pain1"

        /// id's `hover_move_land`, the pictures 112 to 112.
        case land = "hover_move_land"

        /// id's `hover_move_forward`, the pictures 30 to 64.
        case forward = "hover_move_forward"

        /// id's `hover_move_walk`, the pictures 30 to 64.
        case walk = "hover_move_walk"

        /// id's `hover_move_run`, the pictures 30 to 64.
        case run = "hover_move_run"

        /// id's `hover_move_death1`, the pictures 162 to 172.
        case death1 = "hover_move_death1"

        /// id's `hover_move_backward`, the pictures 173 to 196.
        case backward = "hover_move_backward"

        /// id's `hover_move_start_attack`, the pictures 197 to 199.
        case startAttack = "hover_move_start_attack"

        /// id's `hover_move_attack1`, the pictures 200 to 202.
        case attack1 = "hover_move_attack1"

        /// id's `hover_move_end_attack`, the pictures 203 to 204.
        case endAttack = "hover_move_end_attack"
    }

    /// What an icarus does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.run, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `hover_run`.
        case run = "hover_run"

        /// id's function `hover_dead`.
        case lieDead = "hover_dead"

        /// id's function `hover_attack`.
        case attack = "hover_attack"

        /// id's function `hover_fire_blaster`.
        case fireBlaster = "hover_fire_blaster"

        /// id's function `hover_reattack`.
        case reattack = "hover_reattack"
    }

    /// The pictures of an icarus that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attak104 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attak104`.
        static let attak104: UInt16 = 200
    }
}
