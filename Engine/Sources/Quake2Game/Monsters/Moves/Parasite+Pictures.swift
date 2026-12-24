// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_parasite.c. Don't change it by hand.

extension Parasite {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .startFidget: startFidgetPictures
        case .fidget: fidgetPictures
        case .endFidget: endFidgetPictures
        case .stand: standPictures
        case .run: runPictures
        case .startRun: startRunPictures
        case .stopRun: stopRunPictures
        case .walk: walkPictures
        case .startWalk: startWalkPictures
        case .stopWalk: stopWalkPictures
        case .pain1: pain1Pictures
        case .drain: drainPictures
        case .breakOff: breakOffPictures
        case .death: deathPictures
        }
    }

    /// The pictures of id's `parasite_move_start_fidget`.
    private static let startFidgetPictures = MonsterMove<Act>(
        100...103, [.stand(times: 4)], ending: .fidget)

    /// The pictures of id's `parasite_move_fidget`.
    private static let fidgetPictures = MonsterMove<Act>(
        104...109,
        [
            .stand(then: .scratch), .stand(times: 2), .stand(then: .scratch), .stand(times: 2),
        ], ending: .fidgetAgain)

    /// The pictures of id's `parasite_move_end_fidget`.
    private static let endFidgetPictures = MonsterMove<Act>(
        110...117, [.stand(then: .scratch), .stand(times: 7)], ending: .stand)

    /// The pictures of id's `parasite_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        83...99,
        [
            .stand(times: 2), .stand(then: .tap), .stand(), .stand(then: .tap), .stand(times: 3), .stand(then: .tap),
            .stand(), .stand(then: .tap), .stand(times: 3), .stand(then: .tap), .stand(), .stand(then: .tap),
        ], ending: .stand)

    /// The pictures of id's `parasite_move_run`.
    private static let runPictures = MonsterMove<Act>(
        70...76, [.run(30, times: 2), .run(22), .run(19), .run(24), .run(28), .run(25)])

    /// The pictures of id's `parasite_move_start_run`.
    private static let startRunPictures = MonsterMove<Act>(
        68...69, [.run(), .run(30)], ending: .run)

    /// The pictures of id's `parasite_move_stop_run`.
    private static let stopRunPictures = MonsterMove<Act>(
        77...82, [.run(20, times: 2), .run(12), .run(10), .run(times: 2)])

    /// The pictures of id's `parasite_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        70...76, [.walk(30, times: 2), .walk(22), .walk(19), .walk(24), .walk(28), .walk(25)], ending: .walk)

    /// The pictures of id's `parasite_move_start_walk`.
    private static let startWalkPictures = MonsterMove<Act>(
        68...69, [.walk(), .walk(30, then: .walk)])

    /// The pictures of id's `parasite_move_stop_walk`.
    private static let stopWalkPictures = MonsterMove<Act>(
        77...82, [.walk(20, times: 2), .walk(12), .walk(10), .walk(times: 2)])

    /// The pictures of id's `parasite_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        57...67, [.move(times: 6), .move(6), .move(16), .move(-6), .move(-7), .move()], ending: .startRun)

    /// The pictures of id's `parasite_move_drain`.
    private static let drainPictures = MonsterMove<Act>(
        39...56,
        [
            .charge(then: .launch), .charge(), .charge(15, then: .drainAttack), .charge(then: .drainAttack, times: 4),
            .charge(-2, then: .drainAttack, times: 2), .charge(-3, then: .drainAttack), .charge(-2, then: .drainAttack),
            .charge(then: .drainAttack), .charge(-1, then: .drainAttack), .charge(then: .reelIn), .charge(-2, times: 2),
            .charge(-3), .charge(),
        ], ending: .startRun)

    /// The pictures of id's `parasite_move_break`.
    private static let breakOffPictures = MonsterMove<Act>(
        0...31,
        [
            .charge(), .charge(-3), .charge(1), .charge(2), .charge(-3), .charge(1, times: 2), .charge(3), .charge(),
            .charge(-18), .charge(3), .charge(9), .charge(6), .charge(), .charge(-18), .charge(), .charge(8),
            .charge(9), .charge(), .charge(-18), .charge(times: 7), .charge(4), .charge(11), .charge(-2), .charge(-5),
            .charge(1),
        ], ending: .startRun)

    /// The pictures of id's `parasite_move_death`.
    private static let deathPictures = MonsterMove<Act>(
        32...38, [.move(times: 7)], ending: .lieDead)
}
