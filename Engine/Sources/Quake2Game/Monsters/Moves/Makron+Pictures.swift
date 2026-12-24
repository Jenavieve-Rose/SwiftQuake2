// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_boss32.c. Don't change it by hand.

extension Makron {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .run: runPictures
        case .walk: walkPictures
        case .pain6: pain6Pictures
        case .pain5: pain5Pictures
        case .pain4: pain4Pictures
        case .death2: death2Pictures
        case .death3: death3Pictures
        case .sight: sightPictures
        case .attack3: attack3Pictures
        case .attack4: attack4Pictures
        case .attack5: attack5Pictures
        }
    }

    /// The pictures of id's `makron_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        414...473, [.stand(times: 60)])

    /// The pictures of id's `makron_move_run`.
    private static let runPictures = MonsterMove<Act>(
        477...486,
        [
            .run(3, then: .stepLeft), .run(12), .run(8, times: 2), .run(8, then: .stepRight), .run(6), .run(12),
            .run(9), .run(6), .run(12),
        ])

    /// The pictures of id's `makron_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        477...486,
        [
            .walk(3, then: .stepLeft), .walk(12), .walk(8, times: 2), .walk(8, then: .stepRight), .walk(6), .walk(12),
            .walk(9), .walk(6), .walk(12),
        ])

    /// The pictures of id's `makron_move_pain6`.
    private static let pain6Pictures = MonsterMove<Act>(
        387...413,
        [
            .move(times: 15), .move(then: .popUp), .move(times: 7), .move(then: .taunt), .move(times: 3),
        ], ending: .run)

    /// The pictures of id's `makron_move_pain5`.
    private static let pain5Pictures = MonsterMove<Act>(
        383...386, [.move(times: 4)], ending: .run)

    /// The pictures of id's `makron_move_pain4`.
    private static let pain4Pictures = MonsterMove<Act>(
        379...382, [.move(times: 4)], ending: .run)

    /// The pictures of id's `makron_move_death2`.
    private static let death2Pictures = MonsterMove<Act>(
        251...345,
        [
            .move(-15), .move(3), .move(-12), .move(then: .stepLeft), .move(times: 11), .move(11), .move(12),
            .move(11, then: .stepRight), .move(times: 15), .move(5), .move(7), .move(6, then: .stepLeft),
            .move(times: 2), .move(-1), .move(2), .move(times: 13), .move(-6), .move(-4), .move(-6, then: .stepRight),
            .move(-4), .move(-4, then: .stepLeft), .move(times: 4), .move(-2), .move(-5), .move(-3, then: .stepRight),
            .move(-8), .move(-3, then: .stepLeft), .move(-7), .move(-4), .move(-4, then: .stepRight), .move(-6),
            .move(-7), .move(then: .stepLeft), .move(times: 12), .move(-2), .move(times: 2), .move(2), .move(),
            .move(27, then: .breathe), .move(26), .move(then: .splatter), .move(times: 2),
        ], ending: .lieDead)

    /// The pictures of id's `makron_move_death3`.
    private static let death3Pictures = MonsterMove<Act>(
        346...365, [.move(times: 20)])

    /// The pictures of id's `makron_move_sight`.
    private static let sightPictures = MonsterMove<Act>(
        188...200, [.move(times: 13)], ending: .run)

    /// The pictures of id's `makron_move_attack3`.
    private static let attack3Pictures = MonsterMove<Act>(
        201...208, [.charge(times: 3), .charge(then: .fireBFG), .move(times: 4)], ending: .run)

    /// The pictures of id's `makron_move_attack4`.
    private static let attack4Pictures = MonsterMove<Act>(
        209...234, [.charge(times: 4), .move(then: .fireHyperblaster, times: 17), .move(times: 5)], ending: .run)

    /// The pictures of id's `makron_move_attack5`.
    private static let attack5Pictures = MonsterMove<Act>(
        235...250,
        [
            .charge(then: .aimRailgun), .charge(times: 6), .charge(then: .rememberTarget), .move(then: .fireRailgun),
            .move(times: 7),
        ], ending: .run)
}
