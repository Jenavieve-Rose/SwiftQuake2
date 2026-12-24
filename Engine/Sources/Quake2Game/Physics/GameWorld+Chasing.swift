// SPDX-License-Identifier: GPL-2.0-or-later
// M_ChangeYaw, SV_StepDirection, SV_NewChaseDir, SV_CloseEnough and M_MoveToGoal of id's game/m_move.c.
import Foundation
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Turns a monster to where it wants to look, as fast as it can (`M_ChangeYaw`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    public func turnToIdeal(_ number: EntityNumber, in engine: inout some GameEngine) {
        let current = Angle.wrapped(engine[number].state.angles.y)
        let ideal = self[number].idealYaw
        guard current != ideal else { return }
        var move = ideal - current
        if ideal > current {
            if move >= 180 { move -= 360 }
        } else if move <= -180 {
            move += 360
        }
        let speed = self[number].yawSpeed
        if move > 0 {
            if move > speed { move = speed }
        } else if move < -speed {
            move = -speed
        }
        engine[number].state.angles.y = Angle.wrapped(current + move)
    }

    /// Lets a monster step towards its goal, or somewhere else if it can't (`M_MoveToGoal`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - distance: How far.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func moveToGoal(
        _ number: EntityNumber, by distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        let goal = self[number].goal
        guard canStep(number, in: engine) else { return }
        // It doesn't step into its enemy.
        if let enemy = engine.entity(self[number].enemy), isClose(number, to: enemy, by: distance, in: engine) {
            return
        }
        // Now and then it looks for another way, so that it doesn't get stuck.
        if random.next() & 3 != 1,
            try step(number, toward: self[number].idealYaw, by: distance, in: &engine)
        {
            return
        }
        guard engine[number].isInUse, let goal = engine.entity(goal) else { return }
        try chooseDirection(number, toward: goal, by: distance, in: &engine)
    }

    /// Returns whether a step brings an entity to another (`SV_CloseEnough`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - other: The other.
    ///   - distance: How far the step goes.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the boxes are no further apart than that.
    private func isClose(
        _ number: EntityNumber, to other: EntityNumber, by distance: Float, in engine: borrowing some GameEngine
    ) -> Bool {
        let own = engine[number].absoluteBox
        let box = engine[other].absoluteBox
        for axis in 0..<3 {
            if box.minimum[axis] > own.maximum[axis] + distance { return false }
            if box.maximum[axis] < own.minimum[axis] - distance { return false }
        }
        return true
    }

    /// Turns a monster to a direction, and steps there if it already faces it (`SV_StepDirection`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - yaw: The direction, in degrees.
    ///   - distance: How far.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if something is in the way.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func step(
        _ number: EntityNumber, toward yaw: Float, by distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        self[number].idealYaw = yaw
        turnToIdeal(number, in: &engine)
        let oldOrigin = engine[number].state.origin
        let hasMoved = try step(number, by: Self.step(toward: yaw, by: distance), links: false, in: &engine)
        if hasMoved {
            // id minds the difference in one direction only: when the number of the wanted direction is the larger one,
            // the monster steps at once, sideways if need be (bug B-9.6, which is kept).
            let delta = engine[number].state.angles.y - self[number].idealYaw
            if delta > 45, delta < 315 { engine[number].state.origin = oldOrigin }
        }
        engine.link(number)
        try touchTriggers(with: number, in: &engine)
        // A monster that a trigger has removed needn't look for another way.
        return hasMoved || !engine[number].isInUse
    }

    /// Lets a monster step in another direction, the one to its goal if possible (`SV_NewChaseDir`).
    ///
    /// It tries the diagonal, then straight along each axis, the direction it had, all the others, and at last back.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - goal: For what it is making.
    ///   - distance: How far.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func chooseDirection(
        _ number: EntityNumber, toward goal: EntityNumber, by distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        let old = Angle.wrapped(Float(Int32(truncatingLikeX86: Double(self[number].idealYaw / 45)) &* 45))
        let back = Angle.wrapped(old - 180)
        let way = engine[goal].state.origin - engine[number].state.origin
        let alongX: Float? = way.x > 10 ? 0 : way.x < -10 ? 180 : nil
        let alongY: Float? = way.y < -10 ? 270 : way.y > 10 ? 90 : nil
        if let alongX, let alongY {
            let diagonal: Float = alongX == 0 ? (alongY == 90 ? 45 : 315) : (alongY == 90 ? 135 : 225)
            if diagonal != back, try step(number, toward: diagonal, by: distance, in: &engine) { return }
        }
        var straight = [alongX, alongY]
        // id compares whole units here.
        let isFurtherAlongY =
            abs(Int32(truncatingLikeX86: Double(way.y))) > abs(Int32(truncatingLikeX86: Double(way.x)))
        if random.next() & 1 != 0 || isFurtherAlongY { straight.reverse() }
        for case let yaw? in straight where yaw != back {
            if try step(number, toward: yaw, by: distance, in: &engine) { return }
        }
        if try step(number, toward: old, by: distance, in: &engine) { return }
        let around = (0..<8).map { Float($0 * 45) }
        for yaw in random.next() & 1 != 0 ? around : around.reversed() where yaw != back {
            if try step(number, toward: yaw, by: distance, in: &engine) { return }
        }
        if try step(number, toward: back, by: distance, in: &engine) { return }
        self[number].idealYaw = old
        // If the ground was pulled out from below it, it may not have a place where it can stand at all.
        if !standsFirmly(number, in: &engine) { self[number].flags.insert(.isPartlyOnGround) }
    }
}
