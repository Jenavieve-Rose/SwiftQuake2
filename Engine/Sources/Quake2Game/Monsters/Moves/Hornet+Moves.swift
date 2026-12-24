// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_boss2.c. Don't change it by hand.

extension Hornet {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a hornet.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `boss2_move_stand`, the pictures 0 to 20.
        case stand = "boss2_move_stand"

        /// id's `boss2_move_walk`, the pictures 50 to 69.
        case walk = "boss2_move_walk"

        /// id's `boss2_move_run`, the pictures 50 to 69.
        case run = "boss2_move_run"

        /// id's `boss2_move_attack_pre_mg`, the pictures 70 to 78.
        case aimGuns = "boss2_move_attack_pre_mg"

        /// id's `boss2_move_attack_mg`, the pictures 79 to 84.
        case attackWithGuns = "boss2_move_attack_mg"

        /// id's `boss2_move_attack_post_mg`, the pictures 85 to 88.
        case lowerGuns = "boss2_move_attack_post_mg"

        /// id's `boss2_move_attack_rocket`, the pictures 89 to 109.
        case attackRocket = "boss2_move_attack_rocket"

        /// id's `boss2_move_pain_heavy`, the pictures 110 to 127.
        case painHeavy = "boss2_move_pain_heavy"

        /// id's `boss2_move_pain_light`, the pictures 128 to 131.
        case painLight = "boss2_move_pain_light"

        /// id's `boss2_move_death`, the pictures 132 to 180.
        case death = "boss2_move_death"
    }

    /// What a hornet does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.attackWithGuns, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `boss2_attack_mg`.
        case attackWithGuns = "boss2_attack_mg"

        /// id's function `Boss2MachineGun`.
        case fireMachineGuns = "Boss2MachineGun"

        /// id's function `boss2_reattack_mg`.
        case attackWithGunsAgain = "boss2_reattack_mg"

        /// id's function `boss2_run`.
        case run = "boss2_run"

        /// id's function `Boss2Rocket`.
        case fireRocket = "Boss2Rocket"

        /// id's function `BossExplode`.
        case explode = "BossExplode"

        /// id's function `boss2_dead`.
        case lieDead = "boss2_dead"
    }
}
