// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_infantry.c. Don't change it by hand.

extension Infantry {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of an infantry.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `infantry_move_stand`, the pictures 50 to 71.
        case stand = "infantry_move_stand"

        /// id's `infantry_move_fidget`, the pictures 1 to 49.
        case fidget = "infantry_move_fidget"

        /// id's `infantry_move_walk`, the pictures 74 to 85.
        case walk = "infantry_move_walk"

        /// id's `infantry_move_run`, the pictures 92 to 99.
        case run = "infantry_move_run"

        /// id's `infantry_move_pain1`, the pictures 100 to 109.
        case pain1 = "infantry_move_pain1"

        /// id's `infantry_move_pain2`, the pictures 110 to 119.
        case pain2 = "infantry_move_pain2"

        /// id's `infantry_move_death1`, the pictures 125 to 144.
        case death1 = "infantry_move_death1"

        /// id's `infantry_move_death2`, the pictures 145 to 169.
        case death2 = "infantry_move_death2"

        /// id's `infantry_move_death3`, the pictures 170 to 178.
        case death3 = "infantry_move_death3"

        /// id's `infantry_move_duck`, the pictures 120 to 124.
        case duck = "infantry_move_duck"

        /// id's `infantry_move_attack1`, the pictures 184 to 198.
        case attack1 = "infantry_move_attack1"

        /// id's `infantry_move_attack2`, the pictures 199 to 206.
        case attack2 = "infantry_move_attack2"
    }

    /// What an infantry does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.stand, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `infantry_stand`.
        case stand = "infantry_stand"

        /// id's function `infantry_run`.
        case run = "infantry_run"

        /// id's function `infantry_dead`.
        case lieDead = "infantry_dead"

        /// id's function `InfantryMachineGun`.
        case fireMachineGun = "InfantryMachineGun"

        /// id's function `infantry_duck_down`.
        case duckDown = "infantry_duck_down"

        /// id's function `infantry_duck_hold`.
        case duckHold = "infantry_duck_hold"

        /// id's function `infantry_duck_up`.
        case duckUp = "infantry_duck_up"

        /// id's function `infantry_cock_gun`.
        case cockGun = "infantry_cock_gun"

        /// id's function `infantry_fire`.
        case keepFiring = "infantry_fire"

        /// id's function `infantry_swing`.
        case swing = "infantry_swing"

        /// id's function `infantry_smack`.
        case smack = "infantry_smack"
    }

    /// The pictures of an infantry that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.death211 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_death211`.
        static let death211: UInt16 = 155

        /// id's `FRAME_attak111`.
        static let attak111: UInt16 = 194
    }
}
