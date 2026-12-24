// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_actor.c. Don't change it by hand.

extension StageActor {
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
        case .pain3: pain3Pictures
        case .flipoff: flipoffPictures
        case .taunt: tauntPictures
        case .death1: death1Pictures
        case .death2: death2Pictures
        case .attack: attackPictures
        }
    }

    /// The pictures of id's `actor_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        128...167, [.stand(times: 40)])

    /// The pictures of id's `actor_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        251...258, [.walk(), .walk(6), .walk(10), .walk(3), .walk(2), .walk(7), .walk(10), .walk(1)])

    /// The pictures of id's `actor_move_run`.
    private static let runPictures = MonsterMove<Act>(
        93...98, [.run(4), .run(15, times: 2), .run(8), .run(20), .run(15)])

    /// The pictures of id's `actor_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        74...76, [.move(-5), .move(4), .move(1)], ending: .run)

    /// The pictures of id's `actor_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        77...79, [.move(-4), .move(4), .move()], ending: .run)

    /// The pictures of id's `actor_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        80...82, [.move(-1), .move(1), .move()], ending: .run)

    /// The pictures of id's `actor_move_flipoff`.
    private static let flipoffPictures = MonsterMove<Act>(
        39...52, [.turn(times: 14)], ending: .run)

    /// The pictures of id's `actor_move_taunt`.
    private static let tauntPictures = MonsterMove<Act>(
        234...250, [.turn(times: 17)], ending: .run)

    /// The pictures of id's `actor_move_death1`.
    private static let death1Pictures = MonsterMove<Act>(
        4...10, [.move(times: 2), .move(-13), .move(14), .move(3), .move(-2), .move(1)], ending: .lieDead)

    /// The pictures of id's `actor_move_death2`.
    private static let death2Pictures = MonsterMove<Act>(
        11...23,
        [
            .move(), .move(7), .move(-6), .move(-5), .move(1), .move(), .move(-1), .move(-2), .move(-1), .move(-9),
            .move(-13, times: 2), .move(),
        ], ending: .lieDead)

    /// The pictures of id's `actor_move_attack`.
    private static let attackPictures = MonsterMove<Act>(
        0...3, [.charge(-2, then: .fire), .charge(-2), .charge(3), .charge(2)], ending: .run)
}
