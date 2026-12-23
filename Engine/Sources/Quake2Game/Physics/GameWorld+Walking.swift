// SPDX-License-Identifier: GPL-2.0-or-later
// M_walkmove and the walking part of SV_movestep of id's game/m_move.c.
import Foundation
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets an entity on the ground take a step, up or down a stair if it must (`M_walkmove`).
    ///
    /// The part for monsters that fly or swim comes with them in Phase 9.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - yaw: The direction, in degrees.
    ///   - distance: How far it goes.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if it stays where it is.
    /// - Throws: `EngineError` if the level can't go on.
    @discardableResult
    mutating func walk(
        _ number: EntityNumber, toward yaw: Float, by distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        guard engine.entity(self[number].ground) != nil else { return false }
        let radians = Double(Float(Double(yaw) * Double.pi * 2 / 360))
        let move = SIMD3(Float(cos(radians) * Double(distance)), Float(sin(radians) * Double(distance)), 0)
        let oldOrigin = engine[number].state.origin
        guard let hit = findStep(of: number, by: move, in: &engine) else { return false }
        let isPartlyOnGround = self[number].flags.contains(.isPartlyOnGround)
        if hit.trace.fraction == 1 {
            guard isPartlyOnGround else { return false }
            engine.move(number, to: oldOrigin + move)
            try touchTriggers(with: number, in: &engine)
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
        engine.link(number)
        try touchTriggers(with: number, in: &engine)
        return true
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
        if self[number].liquidDepth == 0 {
            var foot = hit.trace.end
            foot.z = foot.z + box.minimum.z + 1
            if !engine.contents(at: foot).isDisjoint(with: .waterMask) { return nil }
        }
        return hit
    }
}
