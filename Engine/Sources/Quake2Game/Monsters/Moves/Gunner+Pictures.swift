// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_gunner.c. Don't change it by hand.

extension Gunner {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .fidget: fidgetPictures
        case .stand: standPictures
        case .walk: walkPictures
        case .run: runPictures
        case .runAndShoot: runAndShootPictures
        case .pain3: pain3Pictures
        case .pain2: pain2Pictures
        case .pain1: pain1Pictures
        case .death: deathPictures
        case .duck: duckPictures
        case .attackChain: attackChainPictures
        case .fireChain: fireChainPictures
        case .endFireChain: endFireChainPictures
        case .attackGrenade: attackGrenadePictures
        }
    }

    /// The pictures of id's `gunner_move_fidget`.
    private static let fidgetPictures = MonsterMove<Act>(
        30...69, [.stand(times: 7), .stand(then: .idleSound), .stand(times: 32)], ending: .stand)

    /// The pictures of id's `gunner_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        0...29,
        [
            .stand(times: 9), .stand(then: .fidget), .stand(times: 9), .stand(then: .fidget), .stand(times: 9),
            .stand(then: .fidget),
        ])

    /// The pictures of id's `gunner_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        76...88,
        [
            .walk(), .walk(3), .walk(4), .walk(5), .walk(7), .walk(2), .walk(6), .walk(4), .walk(2), .walk(7), .walk(5),
            .walk(7), .walk(4),
        ])

    /// The pictures of id's `gunner_move_run`.
    private static let runPictures = MonsterMove<Act>(
        94...101, [.run(26), .run(9, times: 3), .run(15), .run(10), .run(13), .run(6)])

    /// The pictures of id's `gunner_move_runandshoot`.
    private static let runAndShootPictures = MonsterMove<Act>(
        102...107, [.run(32), .run(15), .run(10), .run(18), .run(8), .run(20)])

    /// The pictures of id's `gunner_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        185...189, [.move(-3), .move(1, times: 2), .move(), .move(1)], ending: .run)

    /// The pictures of id's `gunner_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        177...184, [.move(-2), .move(11), .move(6), .move(2), .move(-1), .move(-7), .move(-2), .move(-7)], ending: .run)

    /// The pictures of id's `gunner_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        159...176,
        [
            .move(2), .move(), .move(-5), .move(3), .move(-1), .move(times: 4), .move(1, times: 2), .move(2), .move(1),
            .move(), .move(-2, times: 2), .move(times: 2),
        ], ending: .run)

    /// The pictures of id's `gunner_move_death`.
    private static let deathPictures = MonsterMove<Act>(
        190...200,
        [
            .move(times: 3), .move(-7), .move(-3), .move(-5), .move(8), .move(6), .move(times: 3),
        ], ending: .lieDead)

    /// The pictures of id's `gunner_move_duck`.
    private static let duckPictures = MonsterMove<Act>(
        201...208,
        [
            .move(1, then: .duckDown), .move(1), .move(1, then: .duckHold), .move(), .move(-1, times: 2),
            .move(then: .duckUp), .move(-1),
        ], ending: .run)

    /// The pictures of id's `gunner_move_attack_chain`.
    private static let attackChainPictures = MonsterMove<Act>(
        137...143, [.charge(then: .openGun), .charge(times: 6)], ending: .beginFire)

    /// The pictures of id's `gunner_move_fire_chain`.
    private static let fireChainPictures = MonsterMove<Act>(
        144...151, [.charge(then: .fireBullets, times: 8)], ending: .fireAgain)

    /// The pictures of id's `gunner_move_endfire_chain`.
    private static let endFireChainPictures = MonsterMove<Act>(
        152...158, [.charge(times: 7)], ending: .run)

    /// The pictures of id's `gunner_move_attack_grenade`.
    private static let attackGrenadePictures = MonsterMove<Act>(
        108...128,
        [
            .charge(times: 4), .charge(then: .throwGrenade), .charge(times: 2), .charge(then: .throwGrenade),
            .charge(times: 2), .charge(then: .throwGrenade), .charge(times: 2), .charge(then: .throwGrenade),
            .charge(times: 7),
        ], ending: .run)
}
