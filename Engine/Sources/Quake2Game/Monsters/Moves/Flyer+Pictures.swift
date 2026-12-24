// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_flyer.c. Don't change it by hand.

extension Flyer {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .walk: walkPictures
        case .run: runPictures
        case .start: startPictures
        case .stop: stopPictures
        case .rollRight: rollRightPictures
        case .rollLeft: rollLeftPictures
        case .pain3: pain3Pictures
        case .pain2: pain2Pictures
        case .pain1: pain1Pictures
        case .defense: defensePictures
        case .bankRight: bankRightPictures
        case .bankLeft: bankLeftPictures
        case .attack2: attack2Pictures
        case .startMelee: startMeleePictures
        case .endMelee: endMeleePictures
        case .loopMelee: loopMeleePictures
        }
    }

    /// The pictures of id's `flyer_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        13...57, [.stand(times: 45)])

    /// The pictures of id's `flyer_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        13...57, [.walk(5, times: 45)])

    /// The pictures of id's `flyer_move_run`.
    private static let runPictures = MonsterMove<Act>(
        13...57, [.run(10, times: 45)])

    /// The pictures of id's `flyer_move_start`.
    private static let startPictures = MonsterMove<Act>(
        0...5, [.move(times: 5), .move(then: .nextMove)])

    /// The pictures of id's `flyer_move_stop`.
    private static let stopPictures = MonsterMove<Act>(
        6...12, [.move(times: 6), .move(then: .nextMove)])

    /// The pictures of id's `flyer_move_rollright`.
    private static let rollRightPictures = MonsterMove<Act>(
        119...127, [.move(times: 9)])

    /// The pictures of id's `flyer_move_rollleft`.
    private static let rollLeftPictures = MonsterMove<Act>(
        110...118, [.move(times: 9)])

    /// The pictures of id's `flyer_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        147...150, [.move(times: 4)], ending: .run)

    /// The pictures of id's `flyer_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        143...146, [.move(times: 4)], ending: .run)

    /// The pictures of id's `flyer_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        134...142, [.move(times: 9)], ending: .run)

    /// The pictures of id's `flyer_move_defense`.
    private static let defensePictures = MonsterMove<Act>(
        128...133, [.move(times: 6)])

    /// The pictures of id's `flyer_move_bankright`.
    private static let bankRightPictures = MonsterMove<Act>(
        103...109, [.move(times: 7)])

    /// The pictures of id's `flyer_move_bankleft`.
    private static let bankLeftPictures = MonsterMove<Act>(
        96...102, [.move(times: 7)])

    /// The pictures of id's `flyer_move_attack2`.
    private static let attack2Pictures = MonsterMove<Act>(
        79...95,
        [
            .charge(times: 3), .charge(-10, then: .fireLeft), .charge(-10, then: .fireRight),
            .charge(-10, then: .fireLeft), .charge(-10, then: .fireRight), .charge(-10, then: .fireLeft),
            .charge(-10, then: .fireRight), .charge(-10, then: .fireLeft), .charge(-10, then: .fireRight),
            .charge(times: 6),
        ], ending: .run)

    /// The pictures of id's `flyer_move_start_melee`.
    private static let startMeleePictures = MonsterMove<Act>(
        58...63, [.charge(then: .popBlades), .charge(times: 5)], ending: .loopMelee)

    /// The pictures of id's `flyer_move_end_melee`.
    private static let endMeleePictures = MonsterMove<Act>(
        76...78, [.charge(times: 3)], ending: .run)

    /// The pictures of id's `flyer_move_loop_melee`.
    private static let loopMeleePictures = MonsterMove<Act>(
        64...75,
        [
            .charge(times: 2), .charge(then: .slashLeft), .charge(times: 4), .charge(then: .slashRight),
            .charge(times: 4),
        ], ending: .checkMelee)
}
