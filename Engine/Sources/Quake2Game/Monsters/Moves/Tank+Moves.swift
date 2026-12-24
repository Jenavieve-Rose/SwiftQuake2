// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_tank.c. Don't change it by hand.

extension Tank {
    /// How much larger the steps are than the tables say (`MODEL_SCALE`).
    static let scale: Float = 1

    /// A move of a tank.
    ///
    /// The raw value is id's name for the table, which saved games hold.
    ///
    /// ```swift
    /// begin(.stand, by: number, world: &world)
    /// ```
    enum Move: String, CaseIterable, Sendable {
        /// id's `tank_move_stand`, the pictures 0 to 29.
        case stand = "tank_move_stand"

        /// id's `tank_move_start_walk`, the pictures 30 to 33.
        case startWalk = "tank_move_start_walk"

        /// id's `tank_move_walk`, the pictures 34 to 49.
        case walk = "tank_move_walk"

        /// id's `tank_move_stop_walk`, the pictures 50 to 54.
        case stopWalk = "tank_move_stop_walk"

        /// id's `tank_move_start_run`, the pictures 30 to 33.
        case startRun = "tank_move_start_run"

        /// id's `tank_move_run`, the pictures 34 to 49.
        case run = "tank_move_run"

        /// id's `tank_move_stop_run`, the pictures 50 to 54.
        case stopRun = "tank_move_stop_run"

        /// id's `tank_move_pain1`, the pictures 197 to 200.
        case pain1 = "tank_move_pain1"

        /// id's `tank_move_pain2`, the pictures 201 to 205.
        case pain2 = "tank_move_pain2"

        /// id's `tank_move_pain3`, the pictures 206 to 221.
        case pain3 = "tank_move_pain3"

        /// id's `tank_move_attack_blast`, the pictures 55 to 70.
        case attackBlast = "tank_move_attack_blast"

        /// id's `tank_move_reattack_blast`, the pictures 65 to 70.
        case reattackBlast = "tank_move_reattack_blast"

        /// id's `tank_move_attack_post_blast`, the pictures 71 to 76.
        case attackPostBlast = "tank_move_attack_post_blast"

        /// id's `tank_move_attack_strike`, the pictures 77 to 114.
        case attackStrike = "tank_move_attack_strike"

        /// id's `tank_move_attack_pre_rocket`, the pictures 115 to 135.
        case aimRockets = "tank_move_attack_pre_rocket"

        /// id's `tank_move_attack_fire_rocket`, the pictures 136 to 144.
        case attackWithRockets = "tank_move_attack_fire_rocket"

        /// id's `tank_move_attack_post_rocket`, the pictures 145 to 167.
        case lowerRockets = "tank_move_attack_post_rocket"

        /// id's `tank_move_attack_chain`, the pictures 168 to 196.
        case attackChain = "tank_move_attack_chain"

        /// id's `tank_move_death`, the pictures 222 to 253.
        case death = "tank_move_death"
    }

    /// What a tank does in some pictures of its moves.
    ///
    /// The raw value is id's name for the function. ``perform(_:by:world:engine:)`` carries it out.
    ///
    /// ```swift
    /// try perform(.footstep, by: number, world: &world, engine: &engine)
    /// ```
    enum Act: String, CaseIterable, Sendable {
        /// id's function `tank_footstep`.
        case footstep = "tank_footstep"

        /// id's function `tank_walk`.
        case walk = "tank_walk"

        /// id's function `tank_stand`.
        case stand = "tank_stand"

        /// id's function `tank_run`.
        case run = "tank_run"

        /// id's function `TankBlaster`.
        case fireBlaster = "TankBlaster"

        /// id's function `tank_reattack_blaster`.
        case fireBlasterAgain = "tank_reattack_blaster"

        /// id's function `tank_windup`.
        case windUp = "tank_windup"

        /// id's function `TankStrike`.
        case strike = "TankStrike"

        /// id's function `tank_poststrike`.
        case recoverFromStrike = "tank_poststrike"

        /// id's function `tank_doattack_rocket`.
        case beginRockets = "tank_doattack_rocket"

        /// id's function `TankRocket`.
        case fireRocket = "TankRocket"

        /// id's function `tank_refire_rocket`.
        case fireRocketAgain = "tank_refire_rocket"

        /// id's function `TankMachineGun`.
        case fireMachineGun = "TankMachineGun"

        /// id's function `tank_thud`.
        case thud = "tank_thud"

        /// id's function `tank_dead`.
        case lieDead = "tank_dead"
    }

    /// The pictures of a tank that its functions ask for by name.
    ///
    /// ```swift
    /// if engine[number].state.frame == Picture.attak101 { … }
    /// ```
    enum Picture {
        /// id's `FRAME_attak101`.
        static let attak101: UInt16 = 55

        /// id's `FRAME_attak110`.
        static let attak110: UInt16 = 64

        /// id's `FRAME_attak113`.
        static let attak113: UInt16 = 67

        /// id's `FRAME_attak116`.
        static let attak116: UInt16 = 70

        /// id's `FRAME_attak301`.
        static let attak301: UInt16 = 115

        /// id's `FRAME_attak324`.
        static let attak324: UInt16 = 138

        /// id's `FRAME_attak327`.
        static let attak327: UInt16 = 141

        /// id's `FRAME_attak330`.
        static let attak330: UInt16 = 144

        /// id's `FRAME_attak406`.
        static let attak406: UInt16 = 173

        /// id's `FRAME_attak411`.
        static let attak411: UInt16 = 178

        /// id's `FRAME_attak415`.
        static let attak415: UInt16 = 182

        /// id's `FRAME_attak419`.
        static let attak419: UInt16 = 186
    }
}
