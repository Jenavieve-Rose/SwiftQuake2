// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_parasite.c. Don't change it by hand.

extension Parasite {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a parasite.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.startFidget, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `parasite_move_start_fidget`, the pictures 100 to 103.
        case startFidget = "parasite_move_start_fidget"

        /// id's `parasite_move_fidget`, the pictures 104 to 109.
        case fidget = "parasite_move_fidget"

        /// id's `parasite_move_end_fidget`, the pictures 110 to 117.
        case endFidget = "parasite_move_end_fidget"

        /// id's `parasite_move_stand`, the pictures 83 to 99.
        case stand = "parasite_move_stand"

        /// id's `parasite_move_run`, the pictures 70 to 76.
        case run = "parasite_move_run"

        /// id's `parasite_move_start_run`, the pictures 68 to 69.
        case startRun = "parasite_move_start_run"

        /// id's `parasite_move_stop_run`, the pictures 77 to 82.
        case stopRun = "parasite_move_stop_run"

        /// id's `parasite_move_walk`, the pictures 70 to 76.
        case walk = "parasite_move_walk"

        /// id's `parasite_move_start_walk`, the pictures 68 to 69.
        case startWalk = "parasite_move_start_walk"

        /// id's `parasite_move_stop_walk`, the pictures 77 to 82.
        case stopWalk = "parasite_move_stop_walk"

        /// id's `parasite_move_pain1`, the pictures 57 to 67.
        case pain1 = "parasite_move_pain1"

        /// id's `parasite_move_drain`, the pictures 39 to 56.
        case drain = "parasite_move_drain"

        /// id's `parasite_move_break`, the pictures 0 to 31.
        case breakOff = "parasite_move_break"

        /// id's `parasite_move_death`, the pictures 32 to 38.
        case death = "parasite_move_death"
    }

    /// What a parasite does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.fidget, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `parasite_do_fidget`.
        case fidget = "parasite_do_fidget"

        /// id's function `parasite_scratch`.
        case scratch = "parasite_scratch"

        /// id's function `parasite_refidget`.
        case fidgetAgain = "parasite_refidget"

        /// id's function `parasite_stand`.
        case stand = "parasite_stand"

        /// id's function `parasite_tap`.
        case tap = "parasite_tap"

        /// id's function `parasite_run`.
        case run = "parasite_run"

        /// id's function `parasite_walk`.
        case walk = "parasite_walk"

        /// id's function `parasite_start_run`.
        case startRun = "parasite_start_run"

        /// id's function `parasite_launch`.
        case launch = "parasite_launch"

        /// id's function `parasite_drain_attack`.
        case drainAttack = "parasite_drain_attack"

        /// id's function `parasite_reel_in`.
        case reelIn = "parasite_reel_in"

        /// id's function `parasite_dead`.
        case lieDead = "parasite_dead"
    }

    /// The pictures of a parasite that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.drain03 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_drain03`.
        static let drain03: UInt16 = 41

        /// id's `FRAME_drain04`.
        static let drain04: UInt16 = 42
    }
}
