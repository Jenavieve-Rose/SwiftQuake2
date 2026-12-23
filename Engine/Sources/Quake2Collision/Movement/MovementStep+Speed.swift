// SPDX-License-Identifier: GPL-2.0-or-later
// PM_Friction, PM_Accelerate, PM_AirAccelerate, PM_AddCurrents, PM_WaterMove, PM_AirMove, PM_FlyMove and PM_DeadMove
// of id's qcommon/pmove.c.
import Quake2Foundation

extension MovementStep {
    // MARK: - Slowing down

    /// Slows the player down on the ground, on a ladder and in the water (`PM_Friction`).
    mutating func applyFriction() {
        let speed = velocity.length
        if speed < MovementRules.standstillSpeed {
            velocity.x = 0
            velocity.y = 0
            return
        }
        var drop: Float = 0
        if (result.ground != nil && !groundFlags.contains(.slick)) || isOnLadder {
            drop += max(speed, MovementRules.stopSpeed) * MovementRules.friction * seconds
        }
        if result.liquidDepth != 0, !isOnLadder {
            drop += speed * MovementRules.waterFriction * Float(result.liquidDepth) * seconds
        }
        velocity *= max(speed - drop, 0) / speed
    }

    /// Slows a dead player down on the ground (`PM_DeadMove`).
    mutating func slideDead() {
        guard result.ground != nil else { return }
        let speed = velocity.length - MovementRules.deadSlowdown
        if speed <= 0 {
            velocity = .zero
        } else {
            velocity.normalize()
            velocity *= speed
        }
    }

    // MARK: - Getting faster

    /// Brings the player closer to the wanted speed (`PM_Accelerate`).
    ///
    /// - Parameters:
    ///   - direction: The wanted direction.
    ///   - speed: The wanted speed.
    ///   - acceleration: How fast to get there.
    private mutating func accelerate(towards direction: SIMD3<Float>, speed: Float, acceleration: Float) {
        let missing = speed - velocity.dot(direction)
        guard missing > 0 else { return }
        velocity += min(acceleration * seconds * speed, missing) * direction
    }

    /// Lets the player steer in the air (`PM_AirAccelerate`).
    ///
    /// It is given the acceleration on the ground, not the value of `sv_airaccelerate`, as in id's code (bug B-4.6).
    ///
    /// - Parameters:
    ///   - direction: The wanted direction.
    ///   - speed: The wanted speed.
    private mutating func steerInAir(towards direction: SIMD3<Float>, speed: Float) {
        let missing = min(speed, MovementRules.airControlSpeed) - velocity.dot(direction)
        guard missing > 0 else { return }
        velocity += min(MovementRules.acceleration * speed * seconds, missing) * direction
    }

    /// Splits the wanted velocity into a direction and a speed that isn't too high.
    ///
    /// - Parameters:
    ///   - wanted: The wanted velocity, which is cut to the highest speed.
    ///   - limit: The highest speed.
    /// - Returns: The direction and the speed.
    private static func limit(
        _ wanted: inout SIMD3<Float>, to limit: Float
    ) -> (direction: SIMD3<Float>, speed: Float) {
        var direction = wanted
        let speed = direction.normalize()
        guard speed > limit else { return (direction, speed) }
        wanted *= limit / speed
        return (direction, limit)
    }

    // MARK: - Ways to move

    /// Moves a swimmer (`PM_WaterMove`).
    ///
    /// - Parameter world: What the player can bump into.
    mutating func swim(in world: inout World) {
        let command = result.command
        var wanted = axes.forward * Float(command.forward) + axes.right * Float(command.side)
        if command.forward == 0, command.side == 0, command.up == 0 {
            wanted.z -= MovementRules.sinkSpeed
        } else {
            wanted.z += Float(command.up)
        }
        addCurrents(to: &wanted)
        let (direction, speed) = Self.limit(&wanted, to: MovementRules.topSpeed)
        accelerate(
            towards: direction, speed: speed * MovementRules.swimmingEffort,
            acceleration: MovementRules.waterAcceleration)
        stepAndSlide(in: &world)
    }

    /// Moves a player who walks, climbs or falls (`PM_AirMove`).
    ///
    /// - Parameter world: What the player can bump into.
    mutating func walkOrFall(in world: inout World) {
        var wanted = axes.forward * Float(result.command.forward) + axes.right * Float(result.command.side)
        wanted.z = 0
        addCurrents(to: &wanted)
        let isDucked = result.state.flags.contains(.ducked)
        let (direction, speed) = Self.limit(
            &wanted, to: isDucked ? MovementRules.duckSpeed : MovementRules.topSpeed)

        if isOnLadder {
            accelerate(towards: direction, speed: speed, acceleration: MovementRules.acceleration)
            if wanted.z == 0 {
                // Whoever doesn't climb comes to rest.
                velocity.z =
                    velocity.z > 0 ? max(velocity.z - gravitySpeed, 0) : min(velocity.z + gravitySpeed, 0)
            }
        } else if result.ground != nil {
            velocity.z = 0
            accelerate(towards: direction, speed: speed, acceleration: MovementRules.acceleration)
            if result.state.gravity > 0 {
                velocity.z = 0
            } else {
                // Gravity that points up lifts the player off the ground.
                velocity.z -= gravitySpeed
            }
            if velocity.x == 0, velocity.y == 0 { return }
        } else {
            if hasAirAcceleration {
                steerInAir(towards: direction, speed: speed)
            } else {
                accelerate(towards: direction, speed: speed, acceleration: MovementRules.airAcceleration)
            }
            velocity.z -= gravitySpeed
        }
        stepAndSlide(in: &world)
    }

    /// Moves a spectator through everything (`PM_FlyMove`).
    ///
    /// Whoever lets go of the keys stops at once, but the speed only fades, so another key brings a drift. That is how
    /// id's code does it, and it is kept (bug B-4.10).
    mutating func fly() {
        result.viewHeight = MovementRules.viewHeights.standing
        let speed = velocity.length
        if speed < MovementRules.standstillSpeed {
            velocity = .zero
        } else {
            let drop = max(speed, MovementRules.stopSpeed) * MovementRules.flyingFriction * seconds
            velocity *= max(speed - drop, 0) / speed
        }
        var forward = axes.forward
        var right = axes.right
        forward.normalize()
        right.normalize()
        var wanted = forward * Float(result.command.forward) + right * Float(result.command.side)
        wanted.z += Float(result.command.up)
        let (direction, wantedSpeed) = Self.limit(&wanted, to: MovementRules.topSpeed)
        guard wantedSpeed - velocity.dot(direction) > 0 else { return }
        accelerate(towards: direction, speed: wantedSpeed, acceleration: MovementRules.acceleration)
        origin += seconds * velocity
    }

    // MARK: - Ladders, currents and conveyor belts

    /// Adds what a ladder, a current and a conveyor belt do to the wanted velocity (`PM_AddCurrents`).
    ///
    /// - Parameter wanted: The wanted velocity.
    private func addCurrents(to wanted: inout SIMD3<Float>) {
        if isOnLadder, abs(velocity.z) <= MovementRules.climbSpeed {
            wanted.z = climbingSpeed
            let side = MovementRules.ladderSideSpeed
            wanted.x = min(max(wanted.x, -side), side)
            wanted.y = min(max(wanted.y, -side), side)
        }
        if !result.liquid.isDisjoint(with: .currentMask) {
            let isWading = result.liquidDepth == 1 && result.ground != nil
            let share = isWading ? MovementRules.wadingShare : 1
            wanted += MovementRules.currentSpeed * share * result.liquid.current
        }
        if result.ground != nil { wanted += MovementRules.conveyorSpeed * groundContents.current }
    }

    /// The speed up or down a ladder: where the player looks while walking ahead, or the keys to jump and to duck.
    private var climbingSpeed: Float {
        let speed = MovementRules.climbSpeed
        if result.command.forward > 0 {
            if result.viewAngles.x <= -MovementRules.climbPitch { return speed }
            if result.viewAngles.x >= MovementRules.climbPitch { return -speed }
        }
        return result.command.up > 0 ? speed : result.command.up < 0 ? -speed : 0
    }
}

extension Contents {
    /// The direction that a current or a conveyor belt goes, with 1 for each axis that it has a part in.
    fileprivate var current: SIMD3<Float> {
        /// Returns the part along one axis.
        ///
        /// - Parameters:
        ///   - ahead: The current along the axis.
        ///   - back: The current against it.
        /// - Returns: 1, -1, or 0 for neither or both.
        func part(_ ahead: Contents, _ back: Contents) -> Float {
            (contains(ahead) ? 1 : 0) - (contains(back) ? 1 : 0)
        }
        return SIMD3(
            part(.currentEast, .currentWest), part(.currentNorth, .currentSouth), part(.currentUp, .currentDown))
    }
}
