// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_medic.c. Don't change it by hand.

extension Medic {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a medic.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `medic_move_stand`, the pictures 12 to 101.
        case stand = "medic_move_stand"

        /// id's `medic_move_walk`, the pictures 0 to 11.
        case walk = "medic_move_walk"

        /// id's `medic_move_run`, the pictures 102 to 107.
        case run = "medic_move_run"

        /// id's `medic_move_pain1`, the pictures 108 to 115.
        case pain1 = "medic_move_pain1"

        /// id's `medic_move_pain2`, the pictures 116 to 130.
        case pain2 = "medic_move_pain2"

        /// id's `medic_move_death`, the pictures 147 to 176.
        case death = "medic_move_death"

        /// id's `medic_move_duck`, the pictures 131 to 146.
        case duck = "medic_move_duck"

        /// id's `medic_move_attackHyperBlaster`, the pictures 191 to 206.
        case attackHyperBlaster = "medic_move_attackHyperBlaster"

        /// id's `medic_move_attackBlaster`, the pictures 177 to 190.
        case attackBlaster = "medic_move_attackBlaster"

        /// id's `medic_move_attackCable`, the pictures 209 to 236.
        case attackCable = "medic_move_attackCable"
    }

    /// What a medic does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.idle, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `medic_idle`.
        case idle = "medic_idle"

        /// id's function `medic_run`.
        case run = "medic_run"

        /// id's function `medic_dead`.
        case lieDead = "medic_dead"

        /// id's function `medic_duck_down`.
        case duckDown = "medic_duck_down"

        /// id's function `medic_duck_hold`.
        case duckHold = "medic_duck_hold"

        /// id's function `medic_duck_up`.
        case duckUp = "medic_duck_up"

        /// id's function `medic_fire_blaster`.
        case fireBlaster = "medic_fire_blaster"

        /// id's function `medic_continue`.
        case goOn = "medic_continue"

        /// id's function `medic_hook_launch`.
        case hookLaunch = "medic_hook_launch"

        /// id's function `medic_cable_attack`.
        case cableAttack = "medic_cable_attack"

        /// id's function `medic_hook_retract`.
        case hookRetract = "medic_hook_retract"
    }

    /// The pictures of a medic that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attack9 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attack9`.
        static let attack9: UInt16 = 185

        /// id's `FRAME_attack12`.
        static let attack12: UInt16 = 188

        /// id's `FRAME_attack19`.
        static let attack19: UInt16 = 195

        /// id's `FRAME_attack22`.
        static let attack22: UInt16 = 198

        /// id's `FRAME_attack25`.
        static let attack25: UInt16 = 201

        /// id's `FRAME_attack28`.
        static let attack28: UInt16 = 204

        /// id's `FRAME_attack42`.
        static let attack42: UInt16 = 218

        /// id's `FRAME_attack43`.
        static let attack43: UInt16 = 219

        /// id's `FRAME_attack44`.
        static let attack44: UInt16 = 220

        /// id's `FRAME_attack50`.
        static let attack50: UInt16 = 226
    }
}
