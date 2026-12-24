// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_brain.c. Don't change it by hand.

extension Brain {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .idle: idlePictures
        case .walk1: walk1Pictures
        case .defense: defensePictures
        case .pain3: pain3Pictures
        case .pain2: pain2Pictures
        case .pain1: pain1Pictures
        case .duck: duckPictures
        case .death2: death2Pictures
        case .death1: death1Pictures
        case .attack1: attack1Pictures
        case .attack2: attack2Pictures
        case .run: runPictures
        }
    }

    /// The pictures of id's `brain_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        162...191, [.stand(times: 30)])

    /// The pictures of id's `brain_move_idle`.
    private static let idlePictures = MonsterMove<Act>(
        192...221, [.stand(times: 30)], ending: .stand)

    /// The pictures of id's `brain_move_walk1`.
    private static let walk1Pictures = MonsterMove<Act>(
        0...10,
        [
            .walk(7), .walk(2), .walk(3, times: 2), .walk(1), .walk(times: 2), .walk(9), .walk(-4), .walk(-1), .walk(2),
        ])

    /// The pictures of id's `brain_move_defense`.
    private static let defensePictures = MonsterMove<Act>(
        154...161, [.move(times: 8)])

    /// The pictures of id's `brain_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        117...122, [.move(-2), .move(2), .move(1), .move(3), .move(), .move(-4)], ending: .run)

    /// The pictures of id's `brain_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        109...116, [.move(-2), .move(times: 4), .move(3), .move(1), .move(-2)], ending: .run)

    /// The pictures of id's `brain_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        88...108,
        [
            .move(-6), .move(-2), .move(-6), .move(times: 10), .move(2), .move(), .move(2), .move(1), .move(7), .move(),
            .move(3), .move(-1),
        ], ending: .run)

    /// The pictures of id's `brain_move_duck`.
    private static let duckPictures = MonsterMove<Act>(
        146...153,
        [
            .move(), .move(-2, then: .duckDown), .move(17, then: .duckHold), .move(-3), .move(-1, then: .duckUp),
            .move(-5), .move(-6, times: 2),
        ], ending: .run)

    /// The pictures of id's `brain_move_death2`.
    private static let death2Pictures = MonsterMove<Act>(
        141...145, [.move(times: 3), .move(9), .move()], ending: .lieDead)

    /// The pictures of id's `brain_move_death1`.
    private static let death1Pictures = MonsterMove<Act>(
        123...140, [.move(times: 2), .move(-2), .move(9), .move(times: 14)], ending: .lieDead)

    /// The pictures of id's `brain_move_attack1`.
    private static let attack1Pictures = MonsterMove<Act>(
        53...70,
        [
            .charge(8), .charge(3), .charge(5), .charge(), .charge(-3, then: .swingRight), .charge(), .charge(-5),
            .charge(-7, then: .hitRight), .charge(), .charge(6, then: .swingLeft), .charge(1),
            .charge(2, then: .hitLeft), .charge(-3), .charge(6), .charge(-1), .charge(-3), .charge(2), .charge(-11),
        ], ending: .run)

    /// The pictures of id's `brain_move_attack2`.
    private static let attack2Pictures = MonsterMove<Act>(
        71...87,
        [
            .charge(5), .charge(-4, times: 2), .charge(-3), .charge(then: .chestOpen), .charge(),
            .charge(13, then: .tentacleAttack), .charge(), .charge(2), .charge(), .charge(-9, then: .chestClosed),
            .charge(), .charge(4), .charge(3), .charge(2), .charge(-3), .charge(-6),
        ], ending: .run)

    /// The pictures of id's `brain_move_run`.
    private static let runPictures = MonsterMove<Act>(
        0...10, [.run(9), .run(2), .run(3, times: 2), .run(1), .run(times: 2), .run(10), .run(-4), .run(-1), .run(2)])
}
