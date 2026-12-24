// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_gladiator.c. Don't change it by hand.

extension Gladiator {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .walk: walkPictures
        case .run: runPictures
        case .attackMelee: attackMeleePictures
        case .attackGun: attackGunPictures
        case .pain: painPictures
        case .painAir: painAirPictures
        case .death: deathPictures
        }
    }

    /// The pictures of id's `gladiator_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        0...6, [.stand(times: 7)])

    /// The pictures of id's `gladiator_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        7...22,
        [
            .walk(15), .walk(7), .walk(6), .walk(5), .walk(2), .walk(), .walk(2), .walk(8), .walk(12), .walk(8),
            .walk(5, times: 2), .walk(2, times: 2), .walk(1), .walk(8),
        ])

    /// The pictures of id's `gladiator_move_run`.
    private static let runPictures = MonsterMove<Act>(
        23...28, [.run(23), .run(14, times: 2), .run(21), .run(12), .run(13)])

    /// The pictures of id's `gladiator_move_attack_melee`.
    private static let attackMeleePictures = MonsterMove<Act>(
        29...45,
        [
            .charge(times: 4), .charge(then: .cleaverSwing), .charge(), .charge(then: .strike), .charge(times: 3),
            .charge(then: .cleaverSwing), .charge(times: 2), .charge(then: .strike), .charge(times: 3),
        ], ending: .run)

    /// The pictures of id's `gladiator_move_attack_gun`.
    private static let attackGunPictures = MonsterMove<Act>(
        46...54, [.charge(times: 3), .charge(then: .fireRailgun), .charge(times: 5)], ending: .run)

    /// The pictures of id's `gladiator_move_pain`.
    private static let painPictures = MonsterMove<Act>(
        55...60, [.move(times: 6)], ending: .run)

    /// The pictures of id's `gladiator_move_pain_air`.
    private static let painAirPictures = MonsterMove<Act>(
        83...89, [.move(times: 7)], ending: .run)

    /// The pictures of id's `gladiator_move_death`.
    private static let deathPictures = MonsterMove<Act>(
        61...82, [.move(times: 22)], ending: .lieDead)
}
