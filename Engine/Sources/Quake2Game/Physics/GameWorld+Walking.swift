// SPDX-License-Identifier: GPL-2.0-or-later
// M_walkmove and SV_movestep of id's game/m_move.c.
import Foundation
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets an entity take a step, up or down a stair if it must (`M_walkmove`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - yaw: The direction, in degrees.
    ///   - distance: How far it goes.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if it stays where it is.
    /// - Throws: `EngineError` if the level can't go on.
    @discardableResult
    public mutating func walk(
        _ number: EntityNumber, toward yaw: Float, by distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        guard canStep(number, in: engine) else { return false }
        return try step(number, by: Self.step(toward: yaw, by: distance), links: true, in: &engine)
    }

    /// Returns whether an entity can step: it stands on something, or flies or swims.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if it is falling.
    func canStep(_ number: EntityNumber, in engine: borrowing some GameEngine) -> Bool {
        engine.entity(self[number].ground) != nil || !self[number].flags.isDisjoint(with: [.swims, .flies])
    }

    /// Returns the way of a step.
    ///
    /// - Parameters:
    ///   - yaw: The direction, in degrees.
    ///   - distance: How far it goes.
    /// - Returns: The way, which is level.
    static func step(toward yaw: Float, by distance: Float) -> SIMD3<Float> {
        let radians = Double(Float(Double(yaw) * Double.pi * 2 / 360))
        return SIMD3(Float(cos(radians) * Double(distance)), Float(sin(radians) * Double(distance)), 0)
    }

    /// Lets an entity take a step (`SV_movestep`).
    ///
    /// - Parameters:
    ///   - number: The entity, which can step.
    ///   - move: The way.
    ///   - links: Whether the entity is linked at its new place and touches the triggers there. The caller does so
    ///     otherwise.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if it stays where it is.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func step(
        _ number: EntityNumber, by move: SIMD3<Float>, links: Bool, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        if !self[number].flags.isDisjoint(with: [.swims, .flies]) {
            guard let place = placeInFlight(of: number, after: move, in: &engine) else { return false }
            engine[number].state.origin = place
            if links { try settle(number, in: &engine) }
            return true
        }
        let oldOrigin = engine[number].state.origin
        guard let hit = findStep(of: number, by: move, in: &engine) else { return false }
        let isPartlyOnGround = self[number].flags.contains(.isPartlyOnGround)
        if hit.trace.fraction == 1 {
            // The step leads over an edge. Only what has lost its ground takes it, and falls.
            guard isPartlyOnGround else { return false }
            engine[number].state.origin = oldOrigin + move
            if links { try settle(number, in: &engine) }
            self[number].ground = nil
            return true
        }
        engine[number].state.origin = hit.trace.end
        if standsFirmly(number, in: &engine) {
            self[number].flags.remove(.isPartlyOnGround)
            stand(number, on: hit.entity ?? .world, in: engine)
        } else if !isPartlyOnGround {
            engine[number].state.origin = oldOrigin
            return false
        }
        if links { try settle(number, in: &engine) }
        return true
    }

    /// Links an entity at its new place and lets it touch the triggers there.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func settle(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        engine.link(number)
        try touchTriggers(with: number, in: &engine)
    }

    /// Looks for the ground at the end of a step.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - move: The step.
    ///   - engine: What the game can ask of the server.
    /// - Returns: What is below, or `nil` if something is in the way or the step leads into a liquid.
    private func findStep(
        of number: EntityNumber, by move: SIMD3<Float>, in engine: inout some GameEngine
    ) -> MovementContact<EntityNumber>? {
        let height = self[number].monster.flags.contains(.staysOnLevel) ? 1 : Self.stepHeight
        let box = engine[number].box
        var start = engine[number].state.origin + move
        start.z += height
        let end = SIMD3(start.x, start.y, start.z - height * 2)
        var hit = engine.trace(TraceQuery(from: start, to: end, box: box, mask: .monsterSolidMask), passing: number)
        if hit.trace.isAllSolid { return nil }
        if hit.trace.startsSolid {
            start.z -= height
            hit = engine.trace(TraceQuery(from: start, to: end, box: box, mask: .monsterSolidMask), passing: number)
            if hit.trace.isAllSolid || hit.trace.startsSolid { return nil }
        }
        if self[number].liquidDepth == 0, isInLiquid(at: hit.trace.end, number, in: &engine) { return nil }
        return hit
    }

    /// Returns whether the feet of an entity would be in a liquid at a place.
    ///
    /// - Parameters:
    ///   - place: The place.
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` in water, slime and lava.
    private func isInLiquid(
        at place: SIMD3<Float>, _ number: EntityNumber, in engine: inout some GameEngine
    ) -> Bool {
        var foot = place
        foot.z = foot.z + engine[number].box.minimum.z + 1
        return !engine.contents(at: foot).isDisjoint(with: .waterMask)
    }

    // MARK: Flying and swimming

    /// Returns where a step brings an entity that flies or swims.
    ///
    /// With an enemy it tries to rise or sink to the enemy's height first. It doesn't leave its element.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - move: The way, which is level.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The place, or `nil` if something is in the way.
    private mutating func placeInFlight(
        of number: EntityNumber, after move: SIMD3<Float>, in engine: inout some GameEngine
    ) -> SIMD3<Float>? {
        let start = engine[number].state.origin
        let flags = self[number].flags
        let hasEnemy = engine.entity(self[number].enemy) != nil
        for isRising in hasEnemy ? [true, false] : [false] {
            var end = start + move
            if isRising { end.z += rise(of: number, in: engine) }
            let query = TraceQuery(from: start, to: end, box: engine[number].box, mask: .monsterSolidMask)
            let trace = engine.trace(query, passing: number).trace
            if flags.contains(.flies), self[number].liquidDepth == 0,
                isInLiquid(at: trace.end, number, in: &engine)
            {
                return nil
            }
            if flags.contains(.swims), self[number].liquidDepth < 2,
                !isInLiquid(at: trace.end, number, in: &engine)
            {
                return nil
            }
            if trace.fraction == 1 { return trace.end }
        }
        return nil
    }

    /// Returns how far an entity that flies or swims rises in a step to come to the height of its goal.
    ///
    /// - Parameters:
    ///   - number: The entity, which has an enemy.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The height, which is negative if it sinks.
    private mutating func rise(of number: EntityNumber, in engine: borrowing some GameEngine) -> Float {
        if engine.entity(self[number].goal) == nil { self[number].goal = self[number].enemy }
        guard let goal = engine.entity(self[number].goal) else { return 0 }
        let height = engine[number].state.origin.z - engine[goal].state.origin.z
        guard isPlayer(goal) else { return height > 8 ? -8 : height > 0 ? -height : height < -8 ? 8 : height }
        var rise: Float = height > 40 ? -8 : 0
        let isAtSurface = self[number].flags.contains(.swims) && self[number].liquidDepth < 2
        if !isAtSurface, height < 30 { rise += 8 }
        return rise
    }
}
