// SPDX-License-Identifier: GPL-2.0-or-later
// Made by Reference/monster-tables.py from the tables of id's game/m_tank.c. Don't change it by hand.

extension Tank {
    /// Returns the pictures of a move, from id's tables.
    ///
    /// - Parameter move: The move.
    /// - Returns: The pictures and what the monster does in them.
    static func pictures(of move: Move) -> MonsterMove<Act> {
        switch move {
        case .stand: standPictures
        case .startWalk: startWalkPictures
        case .walk: walkPictures
        case .stopWalk: stopWalkPictures
        case .startRun: startRunPictures
        case .run: runPictures
        case .stopRun: stopRunPictures
        case .pain1: pain1Pictures
        case .pain2: pain2Pictures
        case .pain3: pain3Pictures
        case .attackBlast: attackBlastPictures
        case .reattackBlast: reattackBlastPictures
        case .attackPostBlast: attackPostBlastPictures
        case .attackStrike: attackStrikePictures
        case .aimRockets: aimRocketsPictures
        case .attackWithRockets: attackWithRocketsPictures
        case .lowerRockets: lowerRocketsPictures
        case .attackChain: attackChainPictures
        case .death: deathPictures
        }
    }

    /// The pictures of id's `tank_move_stand`.
    private static let standPictures = MonsterMove<Act>(
        0...29, [.stand(times: 30)])

    /// The pictures of id's `tank_move_start_walk`.
    private static let startWalkPictures = MonsterMove<Act>(
        30...33, [.walk(), .walk(6, times: 2), .walk(11, then: .footstep)], ending: .walk)

    /// The pictures of id's `tank_move_walk`.
    private static let walkPictures = MonsterMove<Act>(
        34...49,
        [
            .walk(4), .walk(5), .walk(3), .walk(2), .walk(5, times: 2), .walk(4), .walk(4, then: .footstep), .walk(3),
            .walk(5), .walk(4), .walk(5), .walk(7, times: 2), .walk(6), .walk(6, then: .footstep),
        ])

    /// The pictures of id's `tank_move_stop_walk`.
    private static let stopWalkPictures = MonsterMove<Act>(
        50...54, [.walk(3, times: 2), .walk(2, times: 2), .walk(4, then: .footstep)], ending: .stand)

    /// The pictures of id's `tank_move_start_run`.
    private static let startRunPictures = MonsterMove<Act>(
        30...33, [.run(), .run(6, times: 2), .run(11, then: .footstep)], ending: .run)

    /// The pictures of id's `tank_move_run`.
    private static let runPictures = MonsterMove<Act>(
        34...49,
        [
            .run(4), .run(5), .run(3), .run(2), .run(5, times: 2), .run(4), .run(4, then: .footstep), .run(3), .run(5),
            .run(4), .run(5), .run(7, times: 2), .run(6), .run(6, then: .footstep),
        ])

    /// The pictures of id's `tank_move_stop_run`.
    private static let stopRunPictures = MonsterMove<Act>(
        50...54, [.run(3, times: 2), .run(2, times: 2), .run(4, then: .footstep)], ending: .walk)

    /// The pictures of id's `tank_move_pain1`.
    private static let pain1Pictures = MonsterMove<Act>(
        197...200, [.move(times: 4)], ending: .run)

    /// The pictures of id's `tank_move_pain2`.
    private static let pain2Pictures = MonsterMove<Act>(
        201...205, [.move(times: 5)], ending: .run)

    /// The pictures of id's `tank_move_pain3`.
    private static let pain3Pictures = MonsterMove<Act>(
        206...221,
        [
            .move(-7), .move(times: 3), .move(2), .move(times: 2), .move(3), .move(), .move(2), .move(times: 5),
            .move(then: .footstep),
        ], ending: .run)

    /// The pictures of id's `tank_move_attack_blast`.
    private static let attackBlastPictures = MonsterMove<Act>(
        55...70,
        [
            .charge(times: 4), .charge(-1), .charge(-2), .charge(-1, times: 2), .charge(), .charge(then: .fireBlaster),
            .charge(times: 2), .charge(then: .fireBlaster), .charge(times: 2), .charge(then: .fireBlaster),
        ], ending: .fireBlasterAgain)

    /// The pictures of id's `tank_move_reattack_blast`.
    private static let reattackBlastPictures = MonsterMove<Act>(
        65...70,
        [
            .charge(times: 2), .charge(then: .fireBlaster), .charge(times: 2), .charge(then: .fireBlaster),
        ], ending: .fireBlasterAgain)

    /// The pictures of id's `tank_move_attack_post_blast`.
    private static let attackPostBlastPictures = MonsterMove<Act>(
        71...76, [.move(times: 2), .move(2), .move(3), .move(2), .move(-2, then: .footstep)], ending: .run)

    /// The pictures of id's `tank_move_attack_strike`.
    private static let attackStrikePictures = MonsterMove<Act>(
        77...114,
        [
            .move(3), .move(2, times: 2), .move(1), .move(6), .move(7), .move(9, then: .footstep), .move(2), .move(1),
            .move(2), .move(2, then: .footstep), .move(2), .move(times: 4), .move(-2, times: 2), .move(then: .windUp),
            .move(times: 6), .move(then: .strike), .move(), .move(-1, times: 5), .move(-3), .move(-10, times: 2),
            .move(-2), .move(-3), .move(-2, then: .footstep),
        ], ending: .recoverFromStrike)

    /// The pictures of id's `tank_move_attack_pre_rocket`.
    private static let aimRocketsPictures = MonsterMove<Act>(
        115...135,
        [
            .charge(times: 11), .charge(1), .charge(2), .charge(7, times: 2), .charge(7, then: .footstep),
            .charge(times: 4), .charge(-3),
        ], ending: .beginRockets)

    /// The pictures of id's `tank_move_attack_fire_rocket`.
    private static let attackWithRocketsPictures = MonsterMove<Act>(
        136...144,
        [
            .charge(-3), .charge(), .charge(then: .fireRocket), .charge(times: 2), .charge(then: .fireRocket),
            .charge(times: 2), .charge(-1, then: .fireRocket),
        ], ending: .fireRocketAgain)

    /// The pictures of id's `tank_move_attack_post_rocket`.
    private static let lowerRocketsPictures = MonsterMove<Act>(
        145...167,
        [
            .charge(), .charge(-1, times: 2), .charge(), .charge(2), .charge(3), .charge(4), .charge(2),
            .charge(times: 3), .charge(-9), .charge(-8), .charge(-7), .charge(-1), .charge(-1, then: .footstep),
            .charge(times: 7),
        ], ending: .run)

    /// The pictures of id's `tank_move_attack_chain`.
    private static let attackChainPictures = MonsterMove<Act>(
        168...196, [.charge(times: 5), .pause(then: .fireMachineGun, times: 19), .charge(times: 5)], ending: .run)

    /// The pictures of id's `tank_move_death`.
    private static let deathPictures = MonsterMove<Act>(
        222...253,
        [
            .move(-7), .move(-2, times: 2), .move(1), .move(3), .move(6), .move(1, times: 2), .move(2), .move(times: 3),
            .move(-2), .move(times: 2), .move(-3), .move(times: 6), .move(-4), .move(-6), .move(-4), .move(-5),
            .move(-7), .move(-15, then: .thud), .move(-5), .move(times: 3),
        ], ending: .lieDead)
}
