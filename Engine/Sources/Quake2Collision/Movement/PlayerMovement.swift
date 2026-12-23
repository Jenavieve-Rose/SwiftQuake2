// SPDX-License-Identifier: GPL-2.0-or-later
// Pmove and PM_ClampAngles of id's qcommon/pmove.c.
public import Quake2Foundation

/// How a player moves (`pmove.c`).
///
/// The server and the player's own machine run the same commands through the same code, so that the player sees at
/// once what the server will say later. Every number is worked out in the order and the precision that C gives it.
///
/// ```swift
/// let result = PlayerMovement.run(command, from: state, in: &world)
/// state = result.state
/// ```
public enum PlayerMovement {
    /// Runs one command (`Pmove`).
    ///
    /// - Parameters:
    ///   - command: What the player wants to do.
    ///   - state: The player before the command.
    ///   - wasMoved: Whether the game has put the player somewhere else since the last command, so that the place may
    ///     have to be put right first (`snapinitial`).
    ///   - hasAirAcceleration: Whether the player can steer in the air as in a race. Any value of `sv_airaccelerate`
    ///     but 0 turns it on, and how large it is makes no difference (bug B-4.6).
    ///   - world: What the player can bump into.
    /// - Returns: What the command did.
    public static func run<World: MovementWorld>(
        _ command: UserCommand, from state: MovementState, wasMoved: Bool = false, hasAirAcceleration: Bool = false,
        in world: inout World
    ) -> MovementResult<World.Entity> {
        var step = MovementStep<World>(command, from: state, hasAirAcceleration: hasAirAcceleration)
        step.run(wasMoved: wasMoved, in: &world)
        return step.result
    }
}

/// One command while it runs (`pml_t`).
struct MovementStep<World: MovementWorld> {
    /// What the command has done so far.
    var result: MovementResult<World.Entity>

    /// The place in full precision.
    var origin: SIMD3<Float>

    /// The speed in full precision.
    var velocity: SIMD3<Float>

    /// The directions that the player faces.
    var axes = AngleAxes(angles: .zero)

    /// How long the command holds (`frametime`).
    let seconds: Float

    /// Whether `sv_airaccelerate` is on.
    let hasAirAcceleration: Bool

    /// How the ground looks and feels (`groundsurface`).
    var groundFlags: SurfaceFlags = []

    /// What the ground is made of, with the way that a conveyor belt goes (`groundcontents`).
    var groundContents: Contents = []

    /// The place to go back to if the player gets stuck (`previous_origin`).
    var previousOrigin: SIMD3<Int16>

    /// Whether the player holds on to a ladder (`ladder`).
    var isOnLadder = false

    /// Prepares a command.
    ///
    /// - Parameters:
    ///   - command: What the player wants to do.
    ///   - state: The player before the command.
    ///   - hasAirAcceleration: Whether `sv_airaccelerate` is on.
    init(_ command: UserCommand, from state: MovementState, hasAirAcceleration: Bool) {
        result = MovementResult(state: state, command: command)
        origin = SIMD3<Float>(state.origin) * MovementRules.networkStep
        velocity = SIMD3<Float>(state.velocity) * MovementRules.networkStep
        previousOrigin = state.origin
        seconds = Float(Double(command.milliseconds) * MovementRules.secondsPerMillisecond)
        self.hasAirAcceleration = hasAirAcceleration
    }

    /// Runs the command.
    ///
    /// - Parameters:
    ///   - wasMoved: Whether the game has put the player somewhere else.
    ///   - world: What the player can bump into.
    mutating func run(wasMoved: Bool, in world: inout World) {
        turn()
        if result.state.kind == .spectator {
            fly()
            snap(in: &world)
            return
        }
        if result.state.kind.isHelpless {
            result.command.forward = 0
            result.command.side = 0
            result.command.up = 0
        }
        if result.state.kind == .frozen { return }

        checkDucking(in: &world)
        if wasMoved { snapStart(in: &world) }
        findGroundAndLiquid(in: &world)
        if result.state.kind == .dead { slideDead() }
        checkLadderAndPoolEdge(in: &world)
        countDown()
        move(in: &world)
        findGroundAndLiquid(in: &world)
        snap(in: &world)
    }

    /// Moves the player in the way that fits where the player is.
    ///
    /// - Parameter world: What the player can bump into.
    private mutating func move(in world: inout World) {
        if result.state.flags.contains(.teleported) { return }
        if result.state.flags.contains(.leavingWater) {
            // There is no control, but the player falls.
            velocity.z -= gravitySpeed
            if velocity.z < 0 { endTimer() }
            stepAndSlide(in: &world)
            return
        }
        checkJump()
        applyFriction()
        if result.liquidDepth >= 2 {
            swim(in: &world)
            return
        }
        var angles = result.viewAngles
        if angles.x > 180 { angles.x -= 360 }
        angles.x /= MovementRules.walkingPitchDivisor
        axes = AngleAxes(angles: angles)
        walkOrFall(in: &world)
    }

    /// The speed that gravity adds in the time of the command.
    var gravitySpeed: Float {
        Float(result.state.gravity) * seconds
    }

    /// Works out where the player looks (`PM_ClampAngles`).
    private mutating func turn() {
        let angles = result.command.angles
        let offsets = result.state.angleOffsets
        if result.state.flags.contains(.teleported) {
            // Without the cut to 16 bits, as in id's code.
            result.viewAngles.y = Self.degrees(Int32(angles.y) + Int32(offsets.y))
        } else {
            let sum = angles &+ offsets
            for axis in 0..<3 { result.viewAngles[axis] = Self.degrees(Int32(sum[axis])) }
            // id's code limited only the view down: it looked for the view up between 180 and 271 degrees, where an
            // angle of 16 bits never is (bug B-4.9).
            result.viewAngles.x = min(max(result.viewAngles.x, -MovementRules.steepestView), MovementRules.steepestView)
        }
        axes = AngleAxes(angles: result.viewAngles)
    }

    /// Returns an angle of the network in degrees (`SHORT2ANGLE`).
    ///
    /// - Parameter angle: The angle, where the whole circle is 65,536.
    /// - Returns: The angle in degrees.
    private static func degrees(_ angle: Int32) -> Float {
        Float(Double(angle) * (360.0 / 65536))
    }

    /// Takes the time of the command from the timer.
    ///
    /// It counts in units of 8 ms and never less than one, so many short commands use it up faster than a few long
    /// ones (bug B-4.8).
    private mutating func countDown() {
        guard result.state.timer != 0 else { return }
        let units = max(result.command.milliseconds >> MovementRules.timerShift, 1)
        if units >= result.state.timer {
            endTimer()
        } else {
            result.state.timer -= units
        }
    }

    /// Ends whatever the timer counts.
    mutating func endTimer() {
        result.state.flags.subtract(.timed)
        result.state.timer = 0
    }
}
