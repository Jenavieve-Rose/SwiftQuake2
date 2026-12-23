// SPDX-License-Identifier: GPL-2.0-or-later
// PM_CatagorizePosition, PM_CheckJump, PM_CheckSpecialMovement and PM_CheckDuck of id's qcommon/pmove.c.
import Quake2Foundation

extension MovementStep {
    /// Finds out what the player stands on and swims in (`PM_CatagorizePosition`).
    ///
    /// - Parameter world: What the player can bump into.
    mutating func findGroundAndLiquid(in world: inout World) {
        if velocity.z > MovementRules.liftOffSpeed {
            result.state.flags.remove(.onGround)
            result.ground = nil
        } else {
            findGround(in: &world)
        }
        findLiquid(in: &world)
    }

    /// Finds out what the player stands on.
    ///
    /// - Parameter world: What the player can bump into.
    private mutating func findGround(in world: inout World) {
        var below = origin
        below.z -= MovementRules.groundDistance
        let contact = world.trace(from: origin, to: below, box: result.box)
        groundFlags = contact.trace.surface.flags
        groundContents = contact.trace.contents
        let isTooSteep = Double(contact.trace.normal.z) < MovementRules.steepestGround && !contact.trace.startsSolid
        result.ground = isTooSteep ? nil : contact.entity
        if result.ground == nil {
            result.state.flags.remove(.onGround)
        } else {
            if result.state.flags.contains(.leavingWater) { endTimer() }
            if !result.state.flags.contains(.onGround) { land() }
        }
        result.touched.append(contact.entity)
    }

    /// Notes that the player has come down, and for how long there is no jump after a hard landing.
    private mutating func land() {
        result.state.flags.insert(.onGround)
        guard velocity.z < MovementRules.landingSpeeds.hard else { return }
        result.state.flags.insert(.landed)
        let isVeryHard = velocity.z < MovementRules.landingSpeeds.veryHard
        result.state.timer = isVeryHard ? MovementRules.landingTimes.veryHard : MovementRules.landingTimes.hard
    }

    /// Finds out how deep the player is in water, slime or lava.
    ///
    /// - Parameter world: What the player can bump into.
    private mutating func findLiquid(in world: inout World) {
        result.liquidDepth = 0
        result.liquid = []
        let feet = result.box.minimum.z
        let eyes = Int32(truncatingLikeX86: Double(result.viewHeight - feet))
        var point = origin
        point.z = origin.z + feet + MovementRules.feetHeight
        let contents = world.contents(at: point)
        guard !contents.isDisjoint(with: .waterMask) else { return }
        result.liquid = contents
        result.liquidDepth = 1
        for height in [eyes / 2, eyes] as InlineArray<2, Int32> {
            point.z = origin.z + feet + Float(height)
            guard !world.contents(at: point).isDisjoint(with: .waterMask) else { return }
            result.liquidDepth += 1
        }
    }

    /// Lets the player jump, or swim up (`PM_CheckJump`).
    mutating func checkJump() {
        if result.state.flags.contains(.landed) { return }
        if result.command.up < MovementRules.jumpCommand {
            result.state.flags.remove(.jumpHeld)
            return
        }
        // The key has to come up between two jumps.
        if result.state.flags.contains(.jumpHeld) || result.state.kind == .dead { return }
        if result.liquidDepth >= 2 {
            swimUp()
            return
        }
        guard result.ground != nil else { return }
        result.state.flags.insert(.jumpHeld)
        result.ground = nil
        velocity.z = max(velocity.z + MovementRules.jumpSpeed, MovementRules.jumpSpeed)
    }

    /// Lets a swimmer rise.
    ///
    /// id's code asks whether the liquid is water and nothing else, so in water with a current, or in water that one
    /// can see through, a swimmer rises only as fast as in lava. That is kept (bug B-4.5). A server's world also counts
    /// the player's own box, as ``Contents/monster``, so there everyone always rises at the slow speed (bug B-4.11).
    private mutating func swimUp() {
        result.ground = nil
        guard velocity.z > MovementRules.sinkingTooFast else { return }
        velocity.z =
            switch result.liquid {
            case .water: MovementRules.swimUpSpeeds.water
            case .slime: MovementRules.swimUpSpeeds.slime
            default: MovementRules.swimUpSpeeds.other
            }
    }

    /// Finds out whether a ladder is ahead, or the edge of a pool to jump onto (`PM_CheckSpecialMovement`).
    ///
    /// - Parameter world: What the player can bump into.
    mutating func checkLadderAndPoolEdge(in world: inout World) {
        guard result.state.timer == 0 else { return }
        var ahead = axes.forward
        ahead.z = 0
        ahead.normalize()
        let trace = world.trace(from: origin, to: origin + MovementRules.ladderDistance * ahead, box: result.box).trace
        isOnLadder = trace.fraction < 1 && trace.contents.contains(.ladder)

        guard result.liquidDepth == 2 else { return }
        var spot = origin + MovementRules.poolEdge.ahead * ahead
        spot.z += MovementRules.poolEdge.up
        guard world.contents(at: spot).contains(.solid) else { return }
        spot.z += MovementRules.poolEdge.above
        guard world.contents(at: spot).isEmpty else { return }
        velocity = ahead * MovementRules.waterExitSpeeds.ahead
        velocity.z = MovementRules.waterExitSpeeds.up
        result.state.flags.insert(.leavingWater)
        result.state.timer = MovementRules.waterExitTime
    }

    /// Lets the player duck and stand up, and sets the box and the eyes (`PM_CheckDuck`).
    ///
    /// - Parameter world: What the player can bump into.
    mutating func checkDucking(in world: inout World) {
        if result.state.kind == .gib {
            result.box = MovementRules.gibBox
            result.viewHeight = MovementRules.viewHeights.gib
            return
        }
        let wantsToDuck = result.command.up < 0 && result.state.flags.contains(.onGround)
        if result.state.kind == .dead || wantsToDuck {
            result.state.flags.insert(.ducked)
        } else if result.state.flags.contains(.ducked) {
            // Only where there is room.
            let contact = world.trace(from: origin, to: origin, box: MovementRules.standingBox)
            if !contact.trace.isAllSolid { result.state.flags.remove(.ducked) }
        }
        let isDucked = result.state.flags.contains(.ducked)
        result.box = isDucked ? MovementRules.duckedBox : MovementRules.standingBox
        result.viewHeight = isDucked ? MovementRules.viewHeights.ducked : MovementRules.viewHeights.standing
    }
}
