// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_flipper.c. Don't change it by hand.

extension Shark {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .runLoop: runLoopPictures
        case .runStart: runStartPictures
        case .walk: walkPictures
        case .startRun: startRunPictures
        case .pain2: pain2Pictures
        case .pain1: pain1Pictures
        case .attack: attackPictures
        case .death: deathPictures
        }
    }

    /// The pictures of id's `flipper_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        41...41, [.stand()])

    /// The pictures of id's `flipper_move_run_loop`.
    private static let runLoopPictures = MonsterMove<Act>(
        70...93, [.run(24, times: 24)])

    /// The pictures of id's `flipper_move_run_start`.
    private static let runStartPictures = MonsterMove<Act>(
        65...70, [.run(8, times: 6)], ending: .runLoop)

    /// The pictures of id's `flipper_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        41...64, [.walk(4, times: 24)])

    /// The pictures of id's `flipper_move_start_run`.
    private static let startRunPictures = MonsterMove<Act>(
        41...45, [.run(8, times: 4), .run(8, then: .run)])

    /// The pictures of id's `flipper_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        94...98, [.move(times: 5)], ending: .run)

    /// The pictures of id's `flipper_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        99...103, [.move(times: 5)], ending: .run)

    /// The pictures of id's `flipper_move_attack`.
    private static let attackPictures = MonsterMove<Act>(
        0...19,
        [
            .charge(then: .growl), .charge(times: 12), .charge(then: .bite), .charge(times: 4), .charge(then: .bite),
            .charge(),
        ], ending: .run)

    /// The pictures of id's `flipper_move_death`.
    private static let deathPictures = MonsterMove<Act>(
        104...159, [.move(times: 56)], ending: .lieDead)
}
