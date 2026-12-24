// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_supertank.c. Don't change it by hand.

extension Supertank {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .run: runPictures
        case .forward: forwardPictures
        case .turnRight: turnRightPictures
        case .turnLeft: turnLeftPictures
        case .pain3: pain3Pictures
        case .pain2: pain2Pictures
        case .pain1: pain1Pictures
        case .death: deathPictures
        case .backward: backwardPictures
        case .attack4: attack4Pictures
        case .attack3: attack3Pictures
        case .attack2: attack2Pictures
        case .attack1: attack1Pictures
        case .endAttack1: endAttack1Pictures
        }
    }

    /// The pictures of id's `supertank_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        194...253, [.stand(times: 60)])

    /// The pictures of id's `supertank_move_run`.
    private static let runPictures = MonsterMove<Act>(
        128...145, [.run(12, then: .treadSound), .run(12, times: 17)])

    /// The pictures of id's `supertank_move_forward`.
    private static let forwardPictures = MonsterMove<Act>(
        128...145, [.walk(4, then: .treadSound), .walk(4, times: 17)])

    /// The pictures of id's `supertank_move_turn_right`.
    private static let turnRightPictures = MonsterMove<Act>(
        176...193, [.move(then: .treadSound), .move(times: 17)], ending: .run)

    /// The pictures of id's `supertank_move_turn_left`.
    private static let turnLeftPictures = MonsterMove<Act>(
        146...163, [.move(then: .treadSound), .move(times: 17)], ending: .run)

    /// The pictures of id's `supertank_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        172...175, [.move(times: 4)], ending: .run)

    /// The pictures of id's `supertank_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        168...171, [.move(times: 4)], ending: .run)

    /// The pictures of id's `supertank_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        164...167, [.move(times: 4)], ending: .run)

    /// The pictures of id's `supertank_move_death`.
    private static let deathPictures = MonsterMove<Act>(
        98...121, [.move(times: 23), .move(then: .explode)], ending: .lieDead)

    /// The pictures of id's `supertank_move_backward`.
    private static let backwardPictures = MonsterMove<Act>(
        80...97, [.walk(then: .treadSound), .walk(times: 17)])

    /// The pictures of id's `supertank_move_attack4`.
    private static let attack4Pictures = MonsterMove<Act>(
        74...79, [.move(times: 6)], ending: .run)

    /// The pictures of id's `supertank_move_attack3`.
    private static let attack3Pictures = MonsterMove<Act>(
        47...73, [.move(times: 27)], ending: .run)

    /// The pictures of id's `supertank_move_attack2`.
    private static let attack2Pictures = MonsterMove<Act>(
        20...46,
        [
            .charge(times: 7), .charge(then: .fireRocket), .move(times: 2), .move(then: .fireRocket), .move(times: 2),
            .move(then: .fireRocket), .move(times: 13),
        ], ending: .run)

    /// The pictures of id's `supertank_move_attack1`.
    private static let attack1Pictures = MonsterMove<Act>(
        0...5, [.charge(then: .fireMachineGun, times: 6)], ending: .reattack1)

    /// The pictures of id's `supertank_move_end_attack1`.
    private static let endAttack1Pictures = MonsterMove<Act>(
        6...19, [.move(times: 14)], ending: .run)
}
