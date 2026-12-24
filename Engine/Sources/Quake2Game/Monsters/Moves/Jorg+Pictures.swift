// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_boss31.c. Don't change it by hand.

extension Jorg {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .run: runPictures
        case .startWalk: startWalkPictures
        case .walk: walkPictures
        case .endWalk: endWalkPictures
        case .pain3: pain3Pictures
        case .pain2: pain2Pictures
        case .pain1: pain1Pictures
        case .death: deathPictures
        case .attack2: attack2Pictures
        case .startAttack1: startAttack1Pictures
        case .attack1: attack1Pictures
        case .endAttack1: endAttack1Pictures
        }
    }

    /// The pictures of id's `jorg_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        112...162,
        [
            .stand(then: .idle), .stand(times: 32), .stand(19), .stand(11, then: .stepLeft), .stand(times: 2),
            .stand(6), .stand(9, then: .stepRight), .stand(times: 7), .stand(-2), .stand(-17, then: .stepLeft),
            .stand(), .stand(-12), .stand(-14, then: .stepRight),
        ])

    /// The pictures of id's `jorg_move_run`.
    private static let runPictures = MonsterMove<Act>(
        168...181,
        [
            .run(17, then: .stepLeft), .run(times: 3), .run(12), .run(8), .run(10), .run(33, then: .stepRight),
            .run(times: 3), .run(9, times: 3),
        ])

    /// The pictures of id's `jorg_move_start_walk`.
    private static let startWalkPictures = MonsterMove<Act>(
        163...167, [.walk(5), .walk(6), .walk(7), .walk(9), .walk(15)])

    /// The pictures of id's `jorg_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        168...181,
        [
            .walk(17), .walk(times: 3), .walk(12), .walk(8), .walk(10), .walk(33), .walk(times: 3), .walk(9, times: 3),
        ])

    /// The pictures of id's `jorg_move_end_walk`.
    private static let endWalkPictures = MonsterMove<Act>(
        182...187, [.walk(11), .walk(times: 3), .walk(8), .walk(-8)])

    /// The pictures of id's `jorg_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        87...111,
        [
            .move(-28), .move(-6), .move(-3, then: .stepLeft), .move(-9), .move(then: .stepRight), .move(times: 3),
            .move(-7), .move(1), .move(-11), .move(-4), .move(times: 2), .move(10), .move(11), .move(), .move(10),
            .move(3), .move(10), .move(7, then: .stepLeft), .move(17), .move(times: 2), .move(then: .stepRight),
        ], ending: .run)

    /// The pictures of id's `jorg_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        84...86, [.move(times: 3)], ending: .run)

    /// The pictures of id's `jorg_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        81...83, [.move(times: 3)], ending: .run)

    /// The pictures of id's `jorg_move_death`.
    private static let deathPictures = MonsterMove<Act>(
        31...80, [.move(times: 48), .move(then: .releaseMakron), .move(then: .explode)], ending: .lieDead)

    /// The pictures of id's `jorg_move_attack2`.
    private static let attack2Pictures = MonsterMove<Act>(
        18...30, [.charge(times: 6), .charge(then: .fireBFG), .move(times: 6)], ending: .run)

    /// The pictures of id's `jorg_move_start_attack1`.
    private static let startAttack1Pictures = MonsterMove<Act>(
        0...7, [.charge(times: 8)], ending: .attack1)

    /// The pictures of id's `jorg_move_attack1`.
    private static let attack1Pictures = MonsterMove<Act>(
        8...13, [.charge(then: .fireMachineGuns, times: 6)], ending: .reattack1)

    /// The pictures of id's `jorg_move_end_attack1`.
    private static let endAttack1Pictures = MonsterMove<Act>(
        14...17, [.move(times: 4)], ending: .run)
}
