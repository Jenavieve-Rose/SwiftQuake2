// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_mutant.c. Don't change it by hand.

extension Mutant {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .idle: idlePictures
        case .walk: walkPictures
        case .startWalk: startWalkPictures
        case .run: runPictures
        case .attack: attackPictures
        case .jump: jumpPictures
        case .pain1: pain1Pictures
        case .pain2: pain2Pictures
        case .pain3: pain3Pictures
        case .death1: death1Pictures
        case .death2: death2Pictures
        }
    }

    /// The pictures of id's `mutant_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        62...112, [.stand(times: 51)])

    /// The pictures of id's `mutant_move_idle`.
    private static let idlePictures = MonsterMove<Act>(
        113...125, [.stand(times: 6), .stand(then: .idleLoop), .stand(times: 6)], ending: .stand)

    /// The pictures of id's `mutant_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        130...141,
        [
            .walk(3), .walk(1), .walk(5), .walk(10), .walk(13), .walk(10), .walk(), .walk(5), .walk(6), .walk(16),
            .walk(15), .walk(6),
        ])

    /// The pictures of id's `mutant_move_start_walk`.
    private static let startWalkPictures = MonsterMove<Act>(
        126...129, [.walk(5, times: 2), .walk(-2), .walk(1)], ending: .walkLoop)

    /// The pictures of id's `mutant_move_run`.
    private static let runPictures = MonsterMove<Act>(
        56...61, [.run(40), .run(40, then: .step), .run(24), .run(5, then: .step), .run(17), .run(10)])

    /// The pictures of id's `mutant_move_attack`.
    private static let attackPictures = MonsterMove<Act>(
        8...14,
        [
            .charge(times: 2), .charge(then: .hitLeft), .charge(times: 2), .charge(then: .hitRight),
            .charge(then: .checkRefire),
        ], ending: .run)

    /// The pictures of id's `mutant_move_jump`.
    private static let jumpPictures = MonsterMove<Act>(
        0...7,
        [
            .charge(), .charge(17), .charge(15, then: .jumpTakeOff), .charge(15), .charge(15, then: .checkLanding),
            .charge(), .charge(3), .charge(),
        ], ending: .run)

    /// The pictures of id's `mutant_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        34...38, [.move(4), .move(-3), .move(-8), .move(2), .move(5)], ending: .run)

    /// The pictures of id's `mutant_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        39...44, [.move(-24), .move(11), .move(5), .move(-2), .move(6), .move(4)], ending: .run)

    /// The pictures of id's `mutant_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        45...55,
        [
            .move(-22), .move(3, times: 2), .move(2), .move(1, times: 2), .move(6), .move(3), .move(2), .move(),
            .move(1),
        ], ending: .run)

    /// The pictures of id's `mutant_move_death1`.
    private static let death1Pictures = MonsterMove<Act>(
        15...23, [.move(times: 9)], ending: .lieDead)

    /// The pictures of id's `mutant_move_death2`.
    private static let death2Pictures = MonsterMove<Act>(
        24...33, [.move(times: 10)], ending: .lieDead)
}
