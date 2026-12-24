// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_boss2.c. Don't change it by hand.

extension Hornet {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .walk: walkPictures
        case .run: runPictures
        case .aimGuns: aimGunsPictures
        case .attackWithGuns: attackWithGunsPictures
        case .lowerGuns: lowerGunsPictures
        case .attackRocket: attackRocketPictures
        case .painHeavy: painHeavyPictures
        case .painLight: painLightPictures
        case .death: deathPictures
        }
    }

    /// The pictures of id's `boss2_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        0...20, [.stand(times: 21)])

    /// The pictures of id's `boss2_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        50...69, [.walk(8, times: 20)])

    /// The pictures of id's `boss2_move_run`.
    private static let runPictures = MonsterMove<Act>(
        50...69, [.run(8, times: 20)])

    /// The pictures of id's `boss2_move_attack_pre_mg`.
    private static let aimGunsPictures = MonsterMove<Act>(
        70...78, [.charge(1, times: 8), .charge(1, then: .attackWithGuns)])

    /// The pictures of id's `boss2_move_attack_mg`.
    private static let attackWithGunsPictures = MonsterMove<Act>(
        79...84, [.charge(1, then: .fireMachineGuns, times: 5), .charge(1, then: .attackWithGunsAgain)])

    /// The pictures of id's `boss2_move_attack_post_mg`.
    private static let lowerGunsPictures = MonsterMove<Act>(
        85...88, [.charge(1, times: 4)], ending: .run)

    /// The pictures of id's `boss2_move_attack_rocket`.
    private static let attackRocketPictures = MonsterMove<Act>(
        89...109, [.charge(1, times: 12), .move(-20, then: .fireRocket), .charge(1, times: 8)], ending: .run)

    /// The pictures of id's `boss2_move_pain_heavy`.
    private static let painHeavyPictures = MonsterMove<Act>(
        110...127, [.move(times: 18)], ending: .run)

    /// The pictures of id's `boss2_move_pain_light`.
    private static let painLightPictures = MonsterMove<Act>(
        128...131, [.move(times: 4)], ending: .run)

    /// The pictures of id's `boss2_move_death`.
    private static let deathPictures = MonsterMove<Act>(
        132...180, [.move(times: 48), .move(then: .explode)], ending: .lieDead)
}
