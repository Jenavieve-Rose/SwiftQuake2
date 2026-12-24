// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_insane.c. Don't change it by hand.

extension Prisoner {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .standNormal: standNormalPictures
        case .standInsane: standInsanePictures
        case .lieDown: lieDownPictures
        case .getUp: getUpPictures
        case .jumpDown: jumpDownPictures
        case .down: downPictures
        case .walkNormal: walkNormalPictures
        case .runNormal: runNormalPictures
        case .walkInsane: walkInsanePictures
        case .runInsane: runInsanePictures
        case .standPain: standPainPictures
        case .standDeath: standDeathPictures
        case .crawl: crawlPictures
        case .crawlFast: crawlFastPictures
        case .crawlPain: crawlPainPictures
        case .crawlDeath: crawlDeathPictures
        case .cross: crossPictures
        case .struggleCross: struggleCrossPictures
        }
    }

    /// The pictures of id's `insane_move_stand_normal`.
    private static let standNormalPictures = MonsterMove<Act>(
        59...64, [.stand(times: 5), .stand(then: .checkDown)], ending: .stand)

    /// The pictures of id's `insane_move_stand_insane`.
    private static let standInsanePictures = MonsterMove<Act>(
        64...93, [.stand(then: .shake), .stand(times: 28), .stand(then: .checkDown)], ending: .stand)

    /// The pictures of id's `insane_move_uptodown`.
    private static let lieDownPictures = MonsterMove<Act>(
        0...39,
        [
            .move(times: 7), .move(then: .moan), .move(times: 12), .move(2.7), .move(4.1), .move(6), .move(7.6),
            .move(3.6), .move(times: 2), .move(then: .fist), .move(times: 5), .move(then: .fist), .move(times: 6),
        ], ending: .lie)

    /// The pictures of id's `insane_move_downtoup`.
    private static let getUpPictures = MonsterMove<Act>(
        40...58,
        [
            .move(-0.7), .move(-1.2), .move(-1.5), .move(-4.5), .move(-3.5), .move(-0.2), .move(), .move(-1.3),
            .move(-3), .move(-2), .move(times: 3), .move(-3.3), .move(-1.6), .move(-0.3), .move(times: 3),
        ], ending: .stand)

    /// The pictures of id's `insane_move_jumpdown`.
    private static let jumpDownPictures = MonsterMove<Act>(
        95...99, [.move(0.2), .move(11.5), .move(5.1), .move(7.1), .move()], ending: .lie)

    /// The pictures of id's `insane_move_down`.
    private static let downPictures = MonsterMove<Act>(
        99...159,
        [
            .move(times: 11), .move(-1.7), .move(-1.6), .move(times: 3), .move(then: .fist), .move(times: 16),
            .move(then: .moan), .move(times: 17), .move(0.5), .move(), .move(-0.2, then: .scream), .move(), .move(0.2),
            .move(0.4), .move(0.6), .move(0.8), .move(0.7), .move(then: .checkUp),
        ], ending: .lie)

    /// The pictures of id's `insane_move_walk_normal`.
    private static let walkNormalPictures = MonsterMove<Act>(
        160...172,
        [
            .walk(then: .scream), .walk(2.5), .walk(3.5), .walk(1.7), .walk(2.3), .walk(2.4), .walk(2.2), .walk(4.2),
            .walk(5.6), .walk(3.3), .walk(2.4), .walk(0.9), .walk(),
        ], ending: .walk)

    /// The pictures of id's `insane_move_run_normal`.
    private static let runNormalPictures = MonsterMove<Act>(
        160...172,
        [
            .walk(then: .scream), .walk(2.5), .walk(3.5), .walk(1.7), .walk(2.3), .walk(2.4), .walk(2.2), .walk(4.2),
            .walk(5.6), .walk(3.3), .walk(2.4), .walk(0.9), .walk(),
        ], ending: .run)

    /// The pictures of id's `insane_move_walk_insane`.
    private static let walkInsanePictures = MonsterMove<Act>(
        173...198,
        [
            .walk(then: .scream), .walk(3.4), .walk(3.6), .walk(2.9), .walk(2.2), .walk(2.6), .walk(), .walk(0.7),
            .walk(4.8), .walk(5.3), .walk(1.1), .walk(2), .walk(0.5), .walk(times: 2), .walk(4.9), .walk(6.7),
            .walk(3.8), .walk(2), .walk(0.2), .walk(), .walk(3.4), .walk(6.4), .walk(5), .walk(1.8), .walk(),
        ], ending: .walk)

    /// The pictures of id's `insane_move_run_insane`.
    private static let runInsanePictures = MonsterMove<Act>(
        173...198,
        [
            .walk(then: .scream), .walk(3.4), .walk(3.6), .walk(2.9), .walk(2.2), .walk(2.6), .walk(), .walk(0.7),
            .walk(4.8), .walk(5.3), .walk(1.1), .walk(2), .walk(0.5), .walk(times: 2), .walk(4.9), .walk(6.7),
            .walk(3.8), .walk(2), .walk(0.2), .walk(), .walk(3.4), .walk(6.4), .walk(5), .walk(1.8), .walk(),
        ], ending: .run)

    /// The pictures of id's `insane_move_stand_pain`.
    private static let standPainPictures = MonsterMove<Act>(
        199...209, [.move(times: 11)], ending: .run)

    /// The pictures of id's `insane_move_stand_death`.
    private static let standDeathPictures = MonsterMove<Act>(
        210...226, [.move(times: 17)], ending: .lieDead)

    /// The pictures of id's `insane_move_crawl`.
    private static let crawlPictures = MonsterMove<Act>(
        227...235,
        [
            .walk(then: .scream), .walk(1.5), .walk(2.1), .walk(3.6), .walk(2), .walk(0.9), .walk(3), .walk(3.4),
            .walk(2.4),
        ])

    /// The pictures of id's `insane_move_runcrawl`.
    private static let crawlFastPictures = MonsterMove<Act>(
        227...235,
        [
            .walk(then: .scream), .walk(1.5), .walk(2.1), .walk(3.6), .walk(2), .walk(0.9), .walk(3), .walk(3.4),
            .walk(2.4),
        ])

    /// The pictures of id's `insane_move_crawl_pain`.
    private static let crawlPainPictures = MonsterMove<Act>(
        236...244, [.move(times: 9)], ending: .run)

    /// The pictures of id's `insane_move_crawl_death`.
    private static let crawlDeathPictures = MonsterMove<Act>(
        245...251, [.move(times: 7)], ending: .lieDead)

    /// The pictures of id's `insane_move_cross`.
    private static let crossPictures = MonsterMove<Act>(
        252...266, [.move(then: .moan), .move(times: 14)], ending: .cross)

    /// The pictures of id's `insane_move_struggle_cross`.
    private static let struggleCrossPictures = MonsterMove<Act>(
        267...281, [.move(then: .scream), .move(times: 14)], ending: .cross)
}
