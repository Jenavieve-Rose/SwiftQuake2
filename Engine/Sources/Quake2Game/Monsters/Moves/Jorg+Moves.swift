// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_boss31.c. Don't change it by hand.

extension Jorg {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of Jorg.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `jorg_move_stand`, the pictures 112 to 162.
        case stand = "jorg_move_stand"

        /// id's `jorg_move_run`, the pictures 168 to 181.
        case run = "jorg_move_run"

        /// id's `jorg_move_start_walk`, the pictures 163 to 167.
        case startWalk = "jorg_move_start_walk"

        /// id's `jorg_move_walk`, the pictures 168 to 181.
        case walk = "jorg_move_walk"

        /// id's `jorg_move_end_walk`, the pictures 182 to 187.
        case endWalk = "jorg_move_end_walk"

        /// id's `jorg_move_pain3`, the pictures 87 to 111.
        case pain3 = "jorg_move_pain3"

        /// id's `jorg_move_pain2`, the pictures 84 to 86.
        case pain2 = "jorg_move_pain2"

        /// id's `jorg_move_pain1`, the pictures 81 to 83.
        case pain1 = "jorg_move_pain1"

        /// id's `jorg_move_death`, the pictures 31 to 80.
        case death = "jorg_move_death"

        /// id's `jorg_move_attack2`, the pictures 18 to 30.
        case attack2 = "jorg_move_attack2"

        /// id's `jorg_move_start_attack1`, the pictures 0 to 7.
        case startAttack1 = "jorg_move_start_attack1"

        /// id's `jorg_move_attack1`, the pictures 8 to 13.
        case attack1 = "jorg_move_attack1"

        /// id's `jorg_move_end_attack1`, the pictures 14 to 17.
        case endAttack1 = "jorg_move_end_attack1"
    }

    /// What Jorg does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.idle, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `jorg_idle`.
        case idle = "jorg_idle"

        /// id's function `jorg_step_left`.
        case stepLeft = "jorg_step_left"

        /// id's function `jorg_step_right`.
        case stepRight = "jorg_step_right"

        /// id's function `jorg_run`.
        case run = "jorg_run"

        /// id's function `MakronToss`.
        case releaseMakron = "MakronToss"

        /// id's function `BossExplode`.
        case explode = "BossExplode"

        /// id's function `jorg_dead`.
        case lieDead = "jorg_dead"

        /// id's function `jorgBFG`.
        case fireBFG = "jorgBFG"

        /// id's function `jorg_attack1`.
        case attack1 = "jorg_attack1"

        /// id's function `jorg_firebullet`.
        case fireMachineGuns = "jorg_firebullet"

        /// id's function `jorg_reattack1`.
        case reattack1 = "jorg_reattack1"
    }

    /// The pictures of Jorg that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attak101 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attak101`.
        static let attak101: UInt16 = 0

        /// id's `FRAME_attak108`.
        static let attak108: UInt16 = 7

        /// id's `FRAME_attak109`.
        static let attak109: UInt16 = 8

        /// id's `FRAME_attak114`.
        static let attak114: UInt16 = 13

        /// id's `FRAME_attak201`.
        static let attak201: UInt16 = 18

        /// id's `FRAME_attak208`.
        static let attak208: UInt16 = 25
    }
}
