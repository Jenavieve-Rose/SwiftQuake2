// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_chick.c. Don't change it by hand.

extension IronMaiden {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .fidget: fidgetPictures
        case .stand: standPictures
        case .startRun: startRunPictures
        case .run: runPictures
        case .walk: walkPictures
        case .pain1: pain1Pictures
        case .pain2: pain2Pictures
        case .pain3: pain3Pictures
        case .death2: death2Pictures
        case .death1: death1Pictures
        case .duck: duckPictures
        case .startAttack1: startAttack1Pictures
        case .attack1: attack1Pictures
        case .endAttack1: endAttack1Pictures
        case .slash: slashPictures
        case .endSlash: endSlashPictures
        case .startSlash: startSlashPictures
        }
    }

    /// The pictures of id's `chick_move_fidget`.
    private static let fidgetPictures = MonsterMove<Act>(
        151...180, [.stand(times: 8), .stand(then: .moan), .stand(times: 21)], ending: .stand)

    /// The pictures of id's `chick_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        121...150, [.stand(times: 29), .stand(then: .fidget)])

    /// The pictures of id's `chick_move_start_run`.
    private static let startRunPictures = MonsterMove<Act>(
        181...190,
        [
            .run(1), .run(times: 2), .run(-1, times: 2), .run(), .run(1), .run(3), .run(6), .run(3),
        ], ending: .run)

    /// The pictures of id's `chick_move_run`.
    private static let runPictures = MonsterMove<Act>(
        191...200, [.run(6), .run(8), .run(13), .run(5), .run(7), .run(4), .run(11), .run(5), .run(9), .run(7)])

    /// The pictures of id's `chick_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        191...200,
        [
            .walk(6), .walk(8), .walk(13), .walk(5), .walk(7), .walk(4), .walk(11), .walk(5), .walk(9), .walk(7),
        ])

    /// The pictures of id's `chick_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        90...94, [.move(times: 5)], ending: .run)

    /// The pictures of id's `chick_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        95...99, [.move(times: 5)], ending: .run)

    /// The pictures of id's `chick_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        100...120,
        [
            .move(times: 2), .move(-6), .move(3), .move(11), .move(3), .move(times: 2), .move(4), .move(1), .move(),
            .move(-3), .move(-4), .move(5), .move(7), .move(-2), .move(3), .move(-5), .move(-2), .move(-8), .move(2),
        ], ending: .run)

    /// The pictures of id's `chick_move_death2`.
    private static let death2Pictures = MonsterMove<Act>(
        60...82,
        [
            .move(-6), .move(), .move(-1), .move(-5), .move(), .move(-1), .move(-2), .move(1), .move(10), .move(2),
            .move(3), .move(1), .move(2), .move(), .move(3, times: 2), .move(1), .move(-3), .move(-5), .move(4),
            .move(15), .move(14), .move(1),
        ], ending: .lieDead)

    /// The pictures of id's `chick_move_death1`.
    private static let death1Pictures = MonsterMove<Act>(
        48...59, [.move(times: 2), .move(-7), .move(4), .move(11), .move(times: 7)], ending: .lieDead)

    /// The pictures of id's `chick_move_duck`.
    private static let duckPictures = MonsterMove<Act>(
        83...89,
        [
            .move(then: .duckDown), .move(1), .move(4, then: .duckHold), .move(-4), .move(-5, then: .duckUp), .move(3),
            .move(1),
        ], ending: .run)

    /// The pictures of id's `chick_move_start_attack1`.
    private static let startAttack1Pictures = MonsterMove<Act>(
        0...12,
        [
            .charge(then: .windUp), .charge(times: 2), .charge(4), .charge(), .charge(-3), .charge(3), .charge(5),
            .charge(7), .charge(times: 3), .charge(then: .attack1),
        ])

    /// The pictures of id's `chick_move_attack1`.
    private static let attack1Pictures = MonsterMove<Act>(
        13...26,
        [
            .charge(19, then: .fireRocket), .charge(-6), .charge(-5), .charge(-2), .charge(-7), .charge(), .charge(1),
            .charge(10, then: .reload), .charge(4), .charge(5), .charge(6, times: 2), .charge(4),
            .charge(3, then: .fireRocketAgain),
        ])

    /// The pictures of id's `chick_move_end_attack1`.
    private static let endAttack1Pictures = MonsterMove<Act>(
        27...31, [.charge(-3), .charge(), .charge(-6), .charge(-4), .charge(-2)], ending: .run)

    /// The pictures of id's `chick_move_slash`.
    private static let slashPictures = MonsterMove<Act>(
        35...43,
        [
            .charge(1), .charge(7, then: .strike), .charge(-7), .charge(1), .charge(-1), .charge(1), .charge(),
            .charge(1), .charge(-2, then: .slashAgain),
        ])

    /// The pictures of id's `chick_move_end_slash`.
    private static let endSlashPictures = MonsterMove<Act>(
        44...47, [.charge(-6), .charge(-1), .charge(-6), .charge()], ending: .run)

    /// The pictures of id's `chick_move_start_slash`.
    private static let startSlashPictures = MonsterMove<Act>(
        32...34, [.charge(1), .charge(8), .charge(3)], ending: .slash)
}
