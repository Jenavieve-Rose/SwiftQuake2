// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_berserk.c. Don't change it by hand.

extension Berserk {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .standFidget: standFidgetPictures
        case .walk: walkPictures
        case .run1: run1Pictures
        case .attackSpike: attackSpikePictures
        case .attackClub: attackClubPictures
        case .attackStrike: attackStrikePictures
        case .pain1: pain1Pictures
        case .pain2: pain2Pictures
        case .death1: death1Pictures
        case .death2: death2Pictures
        }
    }

    /// The pictures of id's `berserk_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        0...4, [.stand(then: .fidget), .stand(times: 4)])

    /// The pictures of id's `berserk_move_stand_fidget`.
    private static let standFidgetPictures = MonsterMove<Act>(
        5...24, [.stand(times: 20)], ending: .stand)

    /// The pictures of id's `berserk_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        25...35,
        [
            .walk(9.1), .walk(6.3), .walk(4.9), .walk(6.7), .walk(6), .walk(8.2), .walk(7.2), .walk(6.1), .walk(4.9),
            .walk(4.7, times: 2),
        ])

    /// The pictures of id's `berserk_move_run1`.
    private static let run1Pictures = MonsterMove<Act>(
        36...41, [.run(21), .run(11), .run(21), .run(25), .run(18), .run(19)])

    /// The pictures of id's `berserk_move_attack_spike`.
    private static let attackSpikePictures = MonsterMove<Act>(
        76...83,
        [
            .charge(times: 2), .charge(then: .swing), .charge(then: .attackSpike), .charge(times: 4),
        ], ending: .run)

    /// The pictures of id's `berserk_move_attack_club`.
    private static let attackClubPictures = MonsterMove<Act>(
        84...95,
        [
            .charge(times: 4), .charge(then: .swing), .charge(times: 3), .charge(then: .attackClub), .charge(times: 3),
        ], ending: .run)

    /// The pictures of id's `berserk_move_attack_strike`.
    private static let attackStrikePictures = MonsterMove<Act>(
        96...109,
        [
            .move(times: 3), .move(then: .swing), .move(times: 3), .move(then: .strike), .move(times: 4), .move(9.7),
            .move(13.6),
        ], ending: .run)

    /// The pictures of id's `berserk_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        199...202, [.move(times: 4)], ending: .run)

    /// The pictures of id's `berserk_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        203...222, [.move(times: 20)], ending: .run)

    /// The pictures of id's `berserk_move_death1`.
    private static let death1Pictures = MonsterMove<Act>(
        223...235, [.move(times: 13)], ending: .lieDead)

    /// The pictures of id's `berserk_move_death2`.
    private static let death2Pictures = MonsterMove<Act>(
        236...243, [.move(times: 8)], ending: .lieDead)
}
