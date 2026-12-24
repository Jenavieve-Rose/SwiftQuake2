// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_float.c. Don't change it by hand.

extension Technician {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand1: stand1Pictures
        case .stand2: stand2Pictures
        case .attack1: attack1Pictures
        case .attack2: attack2Pictures
        case .attack3: attack3Pictures
        case .death: deathPictures
        case .pain1: pain1Pictures
        case .pain2: pain2Pictures
        case .pain3: pain3Pictures
        case .walk: walkPictures
        case .run: runPictures
        }
    }

    /// The pictures of id's `floater_move_stand1`.
    private static let stand1Pictures = MonsterMove<Act>(
        144...195, [.stand(times: 52)])

    /// The pictures of id's `floater_move_stand2`.
    private static let stand2Pictures = MonsterMove<Act>(
        196...247, [.stand(times: 52)])

    /// The pictures of id's `floater_move_attack1`.
    private static let attack1Pictures = MonsterMove<Act>(
        31...44, [.charge(times: 3), .charge(then: .fireBlaster, times: 7), .charge(times: 4)], ending: .run)

    /// The pictures of id's `floater_move_attack2`.
    private static let attack2Pictures = MonsterMove<Act>(
        45...69, [.charge(times: 11), .charge(then: .wham), .charge(times: 13)], ending: .run)

    /// The pictures of id's `floater_move_attack3`.
    private static let attack3Pictures = MonsterMove<Act>(
        70...103, [.charge(times: 8), .charge(then: .zap), .charge(times: 25)], ending: .run)

    /// The pictures of id's `floater_move_death`.
    private static let deathPictures = MonsterMove<Act>(
        104...116, [.move(times: 13)], ending: .lieDead)

    /// The pictures of id's `floater_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        117...123, [.move(times: 7)], ending: .run)

    /// The pictures of id's `floater_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        124...131, [.move(times: 8)], ending: .run)

    /// The pictures of id's `floater_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        132...143, [.move(times: 12)], ending: .run)

    /// The pictures of id's `floater_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        144...195, [.walk(5, times: 52)])

    /// The pictures of id's `floater_move_run`.
    private static let runPictures = MonsterMove<Act>(
        144...195, [.run(13, times: 52)])
}
