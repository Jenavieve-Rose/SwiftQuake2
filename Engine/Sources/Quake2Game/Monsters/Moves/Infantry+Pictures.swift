// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_infantry.c. Don't change it by hand.

extension Infantry {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .fidget: fidgetPictures
        case .walk: walkPictures
        case .run: runPictures
        case .pain1: pain1Pictures
        case .pain2: pain2Pictures
        case .death1: death1Pictures
        case .death2: death2Pictures
        case .death3: death3Pictures
        case .duck: duckPictures
        case .attack1: attack1Pictures
        case .attack2: attack2Pictures
        }
    }

    /// The pictures of id's `infantry_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        50...71, [.stand(times: 22)])

    /// The pictures of id's `infantry_move_fidget`.
    private static let fidgetPictures = MonsterMove<Act>(
        1...49,
        [
            .stand(1), .stand(), .stand(1), .stand(3), .stand(6), .stand(3), .stand(times: 4), .stand(1),
            .stand(times: 4), .stand(1), .stand(), .stand(-1), .stand(times: 2), .stand(1), .stand(), .stand(-2),
            .stand(1, times: 3), .stand(-1), .stand(times: 2), .stand(-1), .stand(times: 5), .stand(-1),
            .stand(times: 2), .stand(1), .stand(times: 2), .stand(-1, times: 2), .stand(), .stand(-3), .stand(-2),
            .stand(-3, times: 2), .stand(-2),
        ], ending: .stand)

    /// The pictures of id's `infantry_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        74...85, [.walk(5), .walk(4, times: 2), .walk(5), .walk(4), .walk(5), .walk(6), .walk(4, times: 4), .walk(5)])

    /// The pictures of id's `infantry_move_run`.
    private static let runPictures = MonsterMove<Act>(
        92...99, [.run(10), .run(20), .run(5), .run(7), .run(30), .run(35), .run(2), .run(6)])

    /// The pictures of id's `infantry_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        100...109,
        [
            .move(-3), .move(-2), .move(-1), .move(-2), .move(-1), .move(1), .move(-1), .move(1), .move(6), .move(2),
        ], ending: .run)

    /// The pictures of id's `infantry_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        110...119,
        [
            .move(-3, times: 2), .move(), .move(-1), .move(-2), .move(times: 2), .move(2), .move(5), .move(2),
        ], ending: .run)

    /// The pictures of id's `infantry_move_death1`.
    private static let death1Pictures = MonsterMove<Act>(
        125...144,
        [
            .move(-4), .move(times: 2), .move(-1), .move(-4), .move(times: 3), .move(-1), .move(3), .move(1, times: 2),
            .move(-2), .move(2, times: 2), .move(9, times: 2), .move(5), .move(-3, times: 2),
        ], ending: .lieDead)

    /// The pictures of id's `infantry_move_death2`.
    private static let death2Pictures = MonsterMove<Act>(
        145...169,
        [
            .move(), .move(1), .move(5), .move(-1), .move(), .move(1, times: 2), .move(4), .move(3), .move(),
            .move(-2, then: .fireMachineGun, times: 2), .move(-3, then: .fireMachineGun),
            .move(-1, then: .fireMachineGun), .move(-2, then: .fireMachineGun), .move(then: .fireMachineGun),
            .move(2, then: .fireMachineGun, times: 2), .move(3, then: .fireMachineGun),
            .move(-10, then: .fireMachineGun), .move(-7, then: .fireMachineGun), .move(-8, then: .fireMachineGun),
            .move(-6), .move(4), .move(),
        ], ending: .lieDead)

    /// The pictures of id's `infantry_move_death3`.
    private static let death3Pictures = MonsterMove<Act>(
        170...178, [.move(times: 3), .move(-6), .move(-11), .move(-3), .move(-11), .move(times: 2)], ending: .lieDead)

    /// The pictures of id's `infantry_move_duck`.
    private static let duckPictures = MonsterMove<Act>(
        120...124,
        [
            .move(-2, then: .duckDown), .move(-5, then: .duckHold), .move(3), .move(4, then: .duckUp), .move(),
        ], ending: .run)

    /// The pictures of id's `infantry_move_attack1`.
    private static let attack1Pictures = MonsterMove<Act>(
        184...198,
        [
            .charge(4), .charge(-1, times: 2), .charge(then: .cockGun), .charge(-1), .charge(1, times: 2), .charge(2),
            .charge(-2), .charge(-3), .charge(1, then: .keepFiring), .charge(5), .charge(-1), .charge(-2), .charge(-3),
        ], ending: .run)

    /// The pictures of id's `infantry_move_attack2`.
    private static let attack2Pictures = MonsterMove<Act>(
        199...206,
        [
            .charge(3), .charge(6), .charge(then: .swing), .charge(8), .charge(5), .charge(8, then: .smack), .charge(6),
            .charge(3),
        ], ending: .run)
}
