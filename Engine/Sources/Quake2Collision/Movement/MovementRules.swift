// SPDX-License-Identifier: GPL-2.0-or-later
// The numbers of id's qcommon/pmove.c.
import Quake2Foundation

/// The numbers that make up how a player moves (`pmove.c`).
///
/// C compares and multiplies with some of them in double precision, so those are doubles here too.
enum MovementRules {
    // MARK: - Speeds, in units a second

    /// The speed below which friction stops a player at once (`PM_Friction`, `PM_FlyMove`).
    static let standstillSpeed: Float = 1

    /// The speed below which friction no longer gets weaker (`pm_stopspeed`).
    static let stopSpeed: Float = 100

    /// The fastest that a player can run, swim or fly (`pm_maxspeed`).
    static let topSpeed: Float = 300

    /// The fastest that a ducking player can walk (`pm_duckspeed`).
    static let duckSpeed: Float = 100

    /// How fast a current carries a player along (`pm_waterspeed`).
    static let currentSpeed: Float = 400

    /// How fast a conveyor belt carries a player along (`PM_AddCurrents`).
    static let conveyorSpeed: Float = 100

    /// How fast a player climbs a ladder, and the speed above which a ladder no longer holds (`PM_AddCurrents`).
    static let climbSpeed: Float = 200

    /// How fast a player on a ladder can move to the side (`PM_AddCurrents`).
    static let ladderSideSpeed: Float = 25

    /// How fast a swimmer who does nothing sinks (`PM_WaterMove`).
    static let sinkSpeed: Float = 60

    /// The speed up to which a player in the air can steer while `sv_airaccelerate` is on (`PM_AirAccelerate`).
    static let airControlSpeed: Float = 30

    /// The speed upwards that a jump gives (`PM_CheckJump`).
    static let jumpSpeed: Float = 270

    /// The speed upwards that the jump key gives in water, in slime and in anything else (`PM_CheckJump`).
    static let swimUpSpeeds: (water: Float, slime: Float, other: Float) = (100, 80, 50)

    /// The speed downwards from which the jump key no longer helps a swimmer (`PM_CheckJump`).
    static let sinkingTooFast: Float = -300

    /// The speeds ahead and up of a jump out of the water (`PM_CheckSpecialMovement`).
    static let waterExitSpeeds: (ahead: Float, up: Float) = (50, 350)

    /// The speed upwards above which a player can't stand on anything (`PM_CatagorizePosition`).
    static let liftOffSpeed: Float = 180

    /// The speeds downwards from which a landing is hard, and very hard (`PM_CatagorizePosition`).
    static let landingSpeeds: (hard: Float, veryHard: Float) = (-200, -400)

    /// The speed that a dead player loses with every command (`PM_DeadMove`).
    static let deadSlowdown: Float = 20

    // MARK: - Acceleration and friction

    /// How fast a player reaches the wanted speed on the ground and in flight (`pm_accelerate`).
    static let acceleration: Float = 10

    /// The same for the air, without `sv_airaccelerate` (`PM_AirMove`).
    static let airAcceleration: Float = 1

    /// The same for the water (`pm_wateraccelerate`).
    static let waterAcceleration: Float = 10

    /// How much the ground slows a player down (`pm_friction`).
    static let friction: Float = 6

    /// How much the air slows a spectator down: half as much again (`PM_FlyMove`).
    static let flyingFriction: Float = 9

    /// How much each level of water slows a player down (`pm_waterfriction`).
    static let waterFriction: Float = 1

    /// The part of the wanted speed that a swimmer reaches (`PM_WaterMove`).
    static let swimmingEffort: Float = 0.5

    /// The part of a current that carries a player who only wades in it (`PM_AddCurrents`).
    static let wadingShare: Float = 0.5

    // MARK: - Obstacles

    /// The highest step that a player walks up without a jump (`STEPSIZE`).
    static let stepHeight: Float = 18

    /// The least height of the normal of ground that one can stand on (`MIN_STEP_NORMAL`).
    static let steepestGround = 0.7

    /// How far below the player the ground may be (`PM_CatagorizePosition`).
    static let groundDistance: Float = 0.25

    /// A little more than all of the speed into a surface is taken away (`PM_StepSlideMove_`).
    static let overbounce: Float = 1.01

    /// The speed along an axis below which a player who hit something stops along it (`STOP_EPSILON`).
    static let stopEpsilon = 0.1

    /// How many times a player can hit something in one move (`numbumps`).
    static let bumpCount = 4

    /// How far ahead a ladder can be (`PM_CheckSpecialMovement`).
    static let ladderDistance: Float = 1

    /// How far ahead, and how high above the origin, the edge of a pool is looked for, and the free place above it.
    static let poolEdge: (ahead: Float, up: Float, above: Float) = (30, 4, 16)

    /// How far above the feet the lowest point is that counts as being in a liquid (`PM_CatagorizePosition`).
    static let feetHeight: Float = 1

    // MARK: - Times, in units of 8 ms

    /// The time after a hard and a very hard landing in which one can't jump (`PM_CatagorizePosition`).
    static let landingTimes: (hard: UInt8, veryHard: UInt8) = (18, 25)

    /// The longest time that a jump out of the water takes (`PM_CheckSpecialMovement`).
    static let waterExitTime: UInt8 = 255

    /// The number of bits that turns milliseconds into units of 8 ms (`Pmove`).
    static let timerShift: UInt8 = 3

    // MARK: - Commands

    /// The part of a second in a millisecond (`Pmove`).
    static let secondsPerMillisecond = 0.001

    /// The size in units of the steps in which the network carries places and speeds (`pmove_state_t`).
    static let networkStep: Float = 0.125

    /// How many times less than the view the direction of walking points up or down (`Pmove`).
    static let walkingPitchDivisor: Float = 3

    /// The least command upwards that counts as a jump (`PM_CheckJump`).
    static let jumpCommand: Int16 = 10

    /// How far up or down one must look to climb a ladder by walking, in degrees (`PM_AddCurrents`).
    static let climbPitch: Float = 15

    // MARK: - Boxes and eyes

    /// How far up or down a player can look, in degrees (`PM_ClampAngles`).
    static let steepestView: Float = 89

    /// The box of a player who stands (`PM_CheckDuck`).
    static let standingBox = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))

    /// The box of a player who ducks or is dead.
    static let duckedBox = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 4))

    /// The box of what is left of a player who was blown to pieces.
    static let gibBox = BoundingBox(from: SIMD3(-16, -16, 0), to: SIMD3(16, 16, 16))

    /// The height of the eyes of a player who stands, who ducks, and who was blown to pieces.
    static let viewHeights: (standing: Float, ducked: Float, gib: Float) = (22, -2, 8)
}
