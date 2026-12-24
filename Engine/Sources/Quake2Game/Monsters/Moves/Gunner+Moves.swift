// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_gunner.c. Don't change it by hand.

extension Gunner {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1.15

    /// A move of a gunner.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.fidget, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `gunner_move_fidget`, the pictures 30 to 69.
        case fidget = "gunner_move_fidget"

        /// id's `gunner_move_stand`, the pictures 0 to 29.
        case stand = "gunner_move_stand"

        /// id's `gunner_move_walk`, the pictures 76 to 88.
        case walk = "gunner_move_walk"

        /// id's `gunner_move_run`, the pictures 94 to 101.
        case run = "gunner_move_run"

        /// id's `gunner_move_runandshoot`, the pictures 102 to 107.
        case runAndShoot = "gunner_move_runandshoot"

        /// id's `gunner_move_pain3`, the pictures 185 to 189.
        case pain3 = "gunner_move_pain3"

        /// id's `gunner_move_pain2`, the pictures 177 to 184.
        case pain2 = "gunner_move_pain2"

        /// id's `gunner_move_pain1`, the pictures 159 to 176.
        case pain1 = "gunner_move_pain1"

        /// id's `gunner_move_death`, the pictures 190 to 200.
        case death = "gunner_move_death"

        /// id's `gunner_move_duck`, the pictures 201 to 208.
        case duck = "gunner_move_duck"

        /// id's `gunner_move_attack_chain`, the pictures 137 to 143.
        case attackChain = "gunner_move_attack_chain"

        /// id's `gunner_move_fire_chain`, the pictures 144 to 151.
        case fireChain = "gunner_move_fire_chain"

        /// id's `gunner_move_endfire_chain`, the pictures 152 to 158.
        case endFireChain = "gunner_move_endfire_chain"

        /// id's `gunner_move_attack_grenade`, the pictures 108 to 128.
        case attackGrenade = "gunner_move_attack_grenade"
    }

    /// What a gunner does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.idleSound, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `gunner_idlesound`.
        case idleSound = "gunner_idlesound"

        /// id's function `gunner_stand`.
        case stand = "gunner_stand"

        /// id's function `gunner_fidget`.
        case fidget = "gunner_fidget"

        /// id's function `gunner_run`.
        case run = "gunner_run"

        /// id's function `gunner_dead`.
        case lieDead = "gunner_dead"

        /// id's function `gunner_duck_down`.
        case duckDown = "gunner_duck_down"

        /// id's function `gunner_duck_hold`.
        case duckHold = "gunner_duck_hold"

        /// id's function `gunner_duck_up`.
        case duckUp = "gunner_duck_up"

        /// id's function `gunner_opengun`.
        case openGun = "gunner_opengun"

        /// id's function `gunner_fire_chain`.
        case beginFire = "gunner_fire_chain"

        /// id's function `GunnerFire`.
        case fireBullets = "GunnerFire"

        /// id's function `gunner_refire_chain`.
        case fireAgain = "gunner_refire_chain"

        /// id's function `GunnerGrenade`.
        case throwGrenade = "GunnerGrenade"
    }

    /// The pictures of a gunner that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attak105 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attak105`.
        static let attak105: UInt16 = 112

        /// id's `FRAME_attak108`.
        static let attak108: UInt16 = 115

        /// id's `FRAME_attak111`.
        static let attak111: UInt16 = 118

        /// id's `FRAME_attak216`.
        static let attak216: UInt16 = 144
    }
}
