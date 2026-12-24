// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_hover.c. Don't change it by hand.

extension Icarus {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .stop1: stop1Pictures
        case .stop2: stop2Pictures
        case .takeOff: takeOffPictures
        case .pain3: pain3Pictures
        case .pain2: pain2Pictures
        case .pain1: pain1Pictures
        case .land: landPictures
        case .forward: forwardPictures
        case .walk: walkPictures
        case .run: runPictures
        case .death1: death1Pictures
        case .backward: backwardPictures
        case .startAttack: startAttackPictures
        case .attack1: attack1Pictures
        case .endAttack: endAttackPictures
        }
    }

    /// The pictures of id's `hover_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        0...29, [.stand(times: 30)])

    /// The pictures of id's `hover_move_stop1`.
    private static let stop1Pictures = MonsterMove<Act>(
        65...73, [.move(times: 9)])

    /// The pictures of id's `hover_move_stop2`.
    private static let stop2Pictures = MonsterMove<Act>(
        74...81, [.move(times: 8)])

    /// The pictures of id's `hover_move_takeoff`.
    private static let takeOffPictures = MonsterMove<Act>(
        82...111,
        [
            .move(), .move(-2), .move(5), .move(-1), .move(1), .move(times: 2), .move(-1, times: 3), .move(),
            .move(2, times: 2), .move(1, times: 2), .move(-6), .move(-9), .move(1), .move(), .move(2, times: 2),
            .move(1, times: 3), .move(2), .move(), .move(2), .move(3), .move(2), .move(),
        ])

    /// The pictures of id's `hover_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        153...161, [.move(times: 9)], ending: .run)

    /// The pictures of id's `hover_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        141...152, [.move(times: 12)], ending: .run)

    /// The pictures of id's `hover_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        113...140,
        [
            .move(times: 2), .move(2), .move(-8), .move(-4), .move(-6), .move(-4), .move(-3), .move(1), .move(times: 3),
            .move(3), .move(1), .move(), .move(2), .move(3), .move(2), .move(7), .move(1), .move(times: 2), .move(2),
            .move(times: 2), .move(5), .move(3), .move(4),
        ], ending: .run)

    /// The pictures of id's `hover_move_land`.
    private static let landPictures = MonsterMove<Act>(
        112...112, [.move()])

    /// The pictures of id's `hover_move_forward`.
    private static let forwardPictures = MonsterMove<Act>(
        30...64, [.move(times: 35)])

    /// The pictures of id's `hover_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        30...64, [.walk(4, times: 35)])

    /// The pictures of id's `hover_move_run`.
    private static let runPictures = MonsterMove<Act>(
        30...64, [.run(10, times: 35)])

    /// The pictures of id's `hover_move_death1`.
    private static let death1Pictures = MonsterMove<Act>(
        162...172, [.move(times: 6), .move(-10), .move(3), .move(5), .move(4), .move(7)], ending: .lieDead)

    /// The pictures of id's `hover_move_backward`.
    private static let backwardPictures = MonsterMove<Act>(
        173...196, [.move(times: 24)])

    /// The pictures of id's `hover_move_start_attack`.
    private static let startAttackPictures = MonsterMove<Act>(
        197...199, [.charge(1, times: 3)], ending: .attack)

    /// The pictures of id's `hover_move_attack1`.
    private static let attack1Pictures = MonsterMove<Act>(
        200...202, [.charge(-10, then: .fireBlaster, times: 2), .charge(then: .reattack)])

    /// The pictures of id's `hover_move_end_attack`.
    private static let endAttackPictures = MonsterMove<Act>(
        203...204, [.charge(1, times: 2)], ending: .run)
}
