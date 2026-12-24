// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_gladiator.c. Don't change it by hand.

extension Gladiator {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a gladiator.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `gladiator_move_stand`, the pictures 0 to 6.
        case stand = "gladiator_move_stand"

        /// id's `gladiator_move_walk`, the pictures 7 to 22.
        case walk = "gladiator_move_walk"

        /// id's `gladiator_move_run`, the pictures 23 to 28.
        case run = "gladiator_move_run"

        /// id's `gladiator_move_attack_melee`, the pictures 29 to 45.
        case attackMelee = "gladiator_move_attack_melee"

        /// id's `gladiator_move_attack_gun`, the pictures 46 to 54.
        case attackGun = "gladiator_move_attack_gun"

        /// id's `gladiator_move_pain`, the pictures 55 to 60.
        case pain = "gladiator_move_pain"

        /// id's `gladiator_move_pain_air`, the pictures 83 to 89.
        case painAir = "gladiator_move_pain_air"

        /// id's `gladiator_move_death`, the pictures 61 to 82.
        case death = "gladiator_move_death"
    }

    /// What a gladiator does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.cleaverSwing, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `gladiator_cleaver_swing`.
        case cleaverSwing = "gladiator_cleaver_swing"

        /// id's function `GaldiatorMelee`.
        case strike = "GaldiatorMelee"

        /// id's function `gladiator_run`.
        case run = "gladiator_run"

        /// id's function `GladiatorGun`.
        case fireRailgun = "GladiatorGun"

        /// id's function `gladiator_dead`.
        case lieDead = "gladiator_dead"
    }
}
