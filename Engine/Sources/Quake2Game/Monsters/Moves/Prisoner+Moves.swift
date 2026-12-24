// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_insane.c. Don't change it by hand.

extension Prisoner {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a prisoner.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.standNormal, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `insane_move_stand_normal`, the pictures 59 to 64.
        case standNormal = "insane_move_stand_normal"

        /// id's `insane_move_stand_insane`, the pictures 64 to 93.
        case standInsane = "insane_move_stand_insane"

        /// id's `insane_move_uptodown`, the pictures 0 to 39.
        case lieDown = "insane_move_uptodown"

        /// id's `insane_move_downtoup`, the pictures 40 to 58.
        case getUp = "insane_move_downtoup"

        /// id's `insane_move_jumpdown`, the pictures 95 to 99.
        case jumpDown = "insane_move_jumpdown"

        /// id's `insane_move_down`, the pictures 99 to 159.
        case down = "insane_move_down"

        /// id's `insane_move_walk_normal`, the pictures 160 to 172.
        case walkNormal = "insane_move_walk_normal"

        /// id's `insane_move_run_normal`, the pictures 160 to 172.
        case runNormal = "insane_move_run_normal"

        /// id's `insane_move_walk_insane`, the pictures 173 to 198.
        case walkInsane = "insane_move_walk_insane"

        /// id's `insane_move_run_insane`, the pictures 173 to 198.
        case runInsane = "insane_move_run_insane"

        /// id's `insane_move_stand_pain`, the pictures 199 to 209.
        case standPain = "insane_move_stand_pain"

        /// id's `insane_move_stand_death`, the pictures 210 to 226.
        case standDeath = "insane_move_stand_death"

        /// id's `insane_move_crawl`, the pictures 227 to 235.
        case crawl = "insane_move_crawl"

        /// id's `insane_move_runcrawl`, the pictures 227 to 235.
        case crawlFast = "insane_move_runcrawl"

        /// id's `insane_move_crawl_pain`, the pictures 236 to 244.
        case crawlPain = "insane_move_crawl_pain"

        /// id's `insane_move_crawl_death`, the pictures 245 to 251.
        case crawlDeath = "insane_move_crawl_death"

        /// id's `insane_move_cross`, the pictures 252 to 266.
        case cross = "insane_move_cross"

        /// id's `insane_move_struggle_cross`, the pictures 267 to 281.
        case struggleCross = "insane_move_struggle_cross"
    }

    /// What a prisoner does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.checkDown, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `insane_checkdown`.
        case checkDown = "insane_checkdown"

        /// id's function `insane_stand`.
        case stand = "insane_stand"

        /// id's function `insane_shake`.
        case shake = "insane_shake"

        /// id's function `insane_moan`.
        case moan = "insane_moan"

        /// id's function `insane_fist`.
        case fist = "insane_fist"

        /// id's function `insane_onground`.
        case lie = "insane_onground"

        /// id's function `insane_scream`.
        case scream = "insane_scream"

        /// id's function `insane_checkup`.
        case checkUp = "insane_checkup"

        /// id's function `insane_walk`.
        case walk = "insane_walk"

        /// id's function `insane_run`.
        case run = "insane_run"

        /// id's function `insane_dead`.
        case lieDead = "insane_dead"

        /// id's function `insane_cross`.
        case cross = "insane_cross"
    }

    /// The pictures of a prisoner that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.stand99 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_stand99`.
        static let stand99: UInt16 = 98

        /// id's `FRAME_stand160`.
        static let stand160: UInt16 = 159

        /// id's `FRAME_crawl1`.
        static let crawl1: UInt16 = 227

        /// id's `FRAME_crawl9`.
        static let crawl9: UInt16 = 235

        /// id's `FRAME_cr_pain10`.
        static let crPain10: UInt16 = 244
    }
}
