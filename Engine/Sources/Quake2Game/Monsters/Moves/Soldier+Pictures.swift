// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_soldier.c. Don't change it by hand.

extension Soldier {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand1: stand1Pictures
        case .stand3: stand3Pictures
        case .walk1: walk1Pictures
        case .walk2: walk2Pictures
        case .startRun: startRunPictures
        case .run: runPictures
        case .pain1: pain1Pictures
        case .pain2: pain2Pictures
        case .pain3: pain3Pictures
        case .pain4: pain4Pictures
        case .attack1: attack1Pictures
        case .attack2: attack2Pictures
        case .attack3: attack3Pictures
        case .attack4: attack4Pictures
        case .attack6: attack6Pictures
        case .duck: duckPictures
        case .death1: death1Pictures
        case .death2: death2Pictures
        case .death3: death3Pictures
        case .death4: death4Pictures
        case .death5: death5Pictures
        case .death6: death6Pictures
        }
    }

    /// The pictures of id's `soldier_move_stand1`.
    private static let stand1Pictures = MonsterMove<Act>(
        146...175, [.stand(then: .idle), .stand(times: 29)], ending: .stand)

    /// The pictures of id's `soldier_move_stand3`.
    private static let stand3Pictures = MonsterMove<Act>(
        176...214, [.stand(times: 21), .stand(then: .cock), .stand(times: 17)], ending: .stand)

    /// The pictures of id's `soldier_move_walk1`.
    private static let walk1Pictures = MonsterMove<Act>(
        215...247,
        [
            .walk(3), .walk(6), .walk(2, times: 3), .walk(1), .walk(6), .walk(5), .walk(3),
            .walk(-1, then: .walk1Random), .walk(times: 23),
        ])

    /// The pictures of id's `soldier_move_walk2`.
    private static let walk2Pictures = MonsterMove<Act>(
        256...265, [.walk(4, times: 2), .walk(9), .walk(8), .walk(5), .walk(1), .walk(3), .walk(7), .walk(6), .walk(7)])

    /// The pictures of id's `soldier_move_start_run`.
    private static let startRunPictures = MonsterMove<Act>(
        97...98, [.run(7), .run(5)], ending: .run)

    /// The pictures of id's `soldier_move_run`.
    private static let runPictures = MonsterMove<Act>(
        99...104, [.run(10), .run(11, times: 2), .run(16), .run(10), .run(15)])

    /// The pictures of id's `soldier_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        50...54, [.move(-3), .move(4), .move(1, times: 2), .move()], ending: .run)

    /// The pictures of id's `soldier_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        55...61, [.move(-13), .move(-1), .move(2), .move(4), .move(2), .move(3), .move(2)], ending: .run)

    /// The pictures of id's `soldier_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        62...79,
        [
            .move(-8), .move(10), .move(-4), .move(-1), .move(-3), .move(), .move(3), .move(times: 4), .move(1),
            .move(), .move(1), .move(2), .move(4), .move(3), .move(2),
        ], ending: .run)

    /// The pictures of id's `soldier_move_pain4`.
    private static let pain4Pictures = MonsterMove<Act>(
        80...96,
        [
            .move(times: 3), .move(-10), .move(-6), .move(8), .move(4), .move(1), .move(), .move(2), .move(5), .move(2),
            .move(-1, times: 2), .move(3), .move(2), .move(),
        ], ending: .run)

    /// The pictures of id's `soldier_move_attack1`.
    private static let attack1Pictures = MonsterMove<Act>(
        0...11,
        [
            .charge(times: 2), .charge(then: .fire1), .charge(times: 2), .charge(then: .attack1Refire1), .charge(),
            .charge(then: .cock), .charge(then: .attack1Refire2), .charge(times: 3),
        ], ending: .run)

    /// The pictures of id's `soldier_move_attack2`.
    private static let attack2Pictures = MonsterMove<Act>(
        12...29,
        [
            .charge(times: 4), .charge(then: .fire2), .charge(times: 2), .charge(then: .attack2Refire1),
            .charge(times: 4), .charge(then: .cock), .charge(), .charge(then: .attack2Refire2), .charge(times: 3),
        ], ending: .run)

    /// The pictures of id's `soldier_move_attack3`.
    private static let attack3Pictures = MonsterMove<Act>(
        30...38,
        [
            .charge(times: 2), .charge(then: .fire3), .charge(times: 2), .charge(then: .attack3Refire),
            .charge(then: .duckUp), .charge(times: 2),
        ], ending: .run)

    /// The pictures of id's `soldier_move_attack4`.
    private static let attack4Pictures = MonsterMove<Act>(
        39...44, [.charge(times: 2), .charge(then: .fire4), .charge(times: 3)], ending: .run)

    /// The pictures of id's `soldier_move_attack6`.
    private static let attack6Pictures = MonsterMove<Act>(
        109...122,
        [
            .charge(10), .charge(4), .charge(12), .charge(11, then: .fire8), .charge(13), .charge(18), .charge(15),
            .charge(14), .charge(11), .charge(8), .charge(11), .charge(12, times: 2), .charge(17, then: .attack6Refire),
        ], ending: .run)

    /// The pictures of id's `soldier_move_duck`.
    private static let duckPictures = MonsterMove<Act>(
        45...49,
        [
            .move(5, then: .duckDown), .move(-1, then: .duckHold), .move(1), .move(then: .duckUp), .move(5),
        ], ending: .run)

    /// The pictures of id's `soldier_move_death1`.
    private static let death1Pictures = MonsterMove<Act>(
        272...307,
        [
            .move(), .move(-10, times: 3), .move(-5), .move(times: 16), .move(then: .fire6), .move(times: 2),
            .move(then: .fire7), .move(times: 11),
        ], ending: .lieDead)

    /// The pictures of id's `soldier_move_death2`.
    private static let death2Pictures = MonsterMove<Act>(
        308...342, [.move(-5, times: 3), .move(times: 32)], ending: .lieDead)

    /// The pictures of id's `soldier_move_death3`.
    private static let death3Pictures = MonsterMove<Act>(
        343...387, [.move(-5, times: 3), .move(times: 42)], ending: .lieDead)

    /// The pictures of id's `soldier_move_death4`.
    private static let death4Pictures = MonsterMove<Act>(
        388...440, [.move(times: 53)], ending: .lieDead)

    /// The pictures of id's `soldier_move_death5`.
    private static let death5Pictures = MonsterMove<Act>(
        441...464, [.move(-5, times: 3), .move(times: 21)], ending: .lieDead)

    /// The pictures of id's `soldier_move_death6`.
    private static let death6Pictures = MonsterMove<Act>(
        465...474, [.move(times: 10)], ending: .lieDead)
}
