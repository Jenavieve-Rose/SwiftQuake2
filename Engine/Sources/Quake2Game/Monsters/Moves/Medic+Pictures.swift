// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_medic.c. Don't change it by hand.

extension Medic {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .walk: walkPictures
        case .run: runPictures
        case .pain1: pain1Pictures
        case .pain2: pain2Pictures
        case .death: deathPictures
        case .duck: duckPictures
        case .attackHyperBlaster: attackHyperBlasterPictures
        case .attackBlaster: attackBlasterPictures
        case .attackCable: attackCablePictures
        }
    }

    /// The pictures of id's `medic_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        12...101, [.stand(then: .idle), .stand(times: 89)])

    /// The pictures of id's `medic_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        0...11,
        [
            .walk(6.2), .walk(18.1), .walk(1), .walk(9), .walk(10), .walk(9), .walk(11), .walk(11.6), .walk(2),
            .walk(9.9), .walk(14), .walk(9.3),
        ])

    /// The pictures of id's `medic_move_run`.
    private static let runPictures = MonsterMove<Act>(
        102...107, [.run(18), .run(22.5), .run(25.4), .run(23.4), .run(24), .run(35.6)])

    /// The pictures of id's `medic_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        108...115, [.move(times: 8)], ending: .run)

    /// The pictures of id's `medic_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        116...130, [.move(times: 15)], ending: .run)

    /// The pictures of id's `medic_move_death`.
    private static let deathPictures = MonsterMove<Act>(
        147...176, [.move(times: 30)], ending: .lieDead)

    /// The pictures of id's `medic_move_duck`.
    private static let duckPictures = MonsterMove<Act>(
        131...146,
        [
            .move(-1, times: 2), .move(-1, then: .duckDown), .move(-1, then: .duckHold), .move(-1, times: 2),
            .move(-1, then: .duckUp), .move(-1, times: 9),
        ], ending: .run)

    /// The pictures of id's `medic_move_attackHyperBlaster`.
    private static let attackHyperBlasterPictures = MonsterMove<Act>(
        191...206, [.charge(times: 4), .charge(then: .fireBlaster, times: 12)], ending: .run)

    /// The pictures of id's `medic_move_attackBlaster`.
    private static let attackBlasterPictures = MonsterMove<Act>(
        177...190,
        [
            .charge(), .charge(5, times: 2), .charge(3), .charge(2), .charge(times: 3), .charge(then: .fireBlaster),
            .charge(times: 2), .charge(then: .fireBlaster), .charge(), .charge(then: .goOn),
        ], ending: .run)

    /// The pictures of id's `medic_move_attackCable`.
    private static let attackCablePictures = MonsterMove<Act>(
        209...236,
        [
            .move(2), .move(3), .move(5), .move(4.4), .charge(4.7), .charge(5), .charge(6), .charge(4), .charge(),
            .move(then: .hookLaunch), .move(then: .cableAttack, times: 9), .move(-15, then: .hookRetract), .move(-1.5),
            .move(-1.2), .move(-3), .move(-2), .move(0.3), .move(0.7), .move(1.2), .move(1.3),
        ], ending: .run)
}
