// SPDX-License-Identifier: GPL-2.0-or-later
// CanDamage and T_RadiusDamage of id's game/g_combat.c.
import Quake2Collision
import Quake2Foundation
public import Quake2Networking

extension GameWorld {
    /// Hurts everything near an explosion (`T_RadiusDamage`).
    ///
    /// - Parameters:
    ///   - inflictor: What explodes.
    ///   - attacker: Who is to blame, who is hurt only half as much; or `nil`.
    ///   - damage: How much it hurts in its middle.
    ///   - ignored: What isn't hurt, or `nil`.
    ///   - radius: How far it reaches.
    ///   - cause: What the message about a death says.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func explode(
        _ inflictor: EntityNumber, attacker: EntityNumber?, damage: Float, ignoring ignored: EntityNumber? = nil,
        radius: Float, cause: CauseOfDeath, in engine: inout some GameEngine
    ) throws(EngineError) {
        var previous: EntityNumber?
        // The place is read anew for each entity, as in id's code, because a hit can change it.
        while let found = entity(
            near: engine[inflictor].state.origin, within: radius, after: previous, in: engine)
        {
            previous = found
            guard found != ignored, self[found].vulnerability != .none else { continue }
            let origin = engine[found].state.origin
            let center = engine[inflictor].state.origin
            let box = engine[found].box
            let away = center - (origin + 0.5 * (box.minimum + box.maximum))
            var points = Float(Double(damage) - 0.5 * Double(away.length))
            if found == attacker { points = Float(Double(points) * 0.5) }
            guard points > 0, canReach(found, from: inflictor, in: &engine) else { continue }
            let amount = Int32(truncatingLikeX86: Double(points))
            var hit = Hit(
                from: inflictor, at: center, along: origin - center, damage: amount, knockback: amount,
                options: .isIndirect, cause: cause)
            hit.attacker = attacker
            try hurt(found, by: hit, in: &engine)
        }
    }

    /// Returns whether an explosion can hurt an entity, or a wall is between them (`CanDamage`).
    ///
    /// - Parameters:
    ///   - target: The entity.
    ///   - inflictor: What explodes.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the middle of the entity or one of four points beside it can be reached.
    func canReach(
        _ target: EntityNumber, from inflictor: EntityNumber, in engine: inout some GameEngine
    ) -> Bool {
        let start = engine[inflictor].state.origin
        func reach(_ end: SIMD3<Float>) -> (isFree: Bool, entity: EntityNumber?) {
            let query = TraceQuery(from: start, to: end, box: .point, mask: .solidMask)
            let hit = engine.trace(query, passing: inflictor)
            return (hit.trace.fraction == 1, hit.entity)
        }
        // The origin of a brush model is that of the map, so its middle is looked for.
        if self[target].movement == .push {
            let box = engine[target].absoluteBox
            let way = reach(0.5 * (box.minimum + box.maximum))
            return way.isFree || way.entity == target
        }
        let origin = engine[target].state.origin
        let offsets: [SIMD3<Float>] = [.zero, [15, 15, 0], [15, -15, 0], [-15, 15, 0], [-15, -15, 0]]
        return offsets.contains { reach(origin + $0).isFree }
    }
}
