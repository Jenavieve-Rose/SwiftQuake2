// SPDX-License-Identifier: GPL-2.0-or-later
// check_dodge and fire_hit of id's game/g_weapon.c.
import Quake2Collision
import Quake2Foundation
public import Quake2Networking

extension GameWorld {
    /// Lets a monster hit its enemy with a fist, a claw or a blade (`fire_hit`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - aim: How far the blow reaches, and how far to the right of the monster and above it.
    ///   - damage: How much health it costs.
    ///   - knockback: How hard it pushes.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it hits a player or a monster.
    /// - Throws: `EngineError` if the level can't go on.
    @discardableResult
    public mutating func strike(
        by number: EntityNumber, _ aim: SIMD3<Float>, damage: Int32, knockback: Int32,
        in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        guard let enemy = engine.entity(self[number].enemy) else { return false }
        let origin = engine[number].state.origin
        let way = engine[enemy].state.origin - origin
        var range = way.length
        guard range <= aim.x else { return false }
        let own = engine[number].box
        let box = engine[enemy].box
        var side = aim.y
        if side > own.minimum.x, side < own.maximum.x {
            // The blow goes straight ahead, and ends where the enemy begins.
            range -= box.maximum.x
        } else {
            side = side < 0 ? box.minimum.x : box.maximum.x
        }
        // id multiplies the whole way by its length here, so that the ray goes far past the enemy (bug B-9.16). What
        // it hits first is the same.
        let hit = Self.trace(from: origin, to: origin + range * way, passing: number, .shotMask, in: &engine)
        var target = hit.entity ?? .world
        if hit.trace.fraction < 1 {
            guard self[target].vulnerability != .none else { return false }
            if engine[target].flags.contains(.monster) || isPlayer(target) { target = enemy }
        }
        let axes = AngleAxes(angles: engine[number].state.angles)
        var point = origin + range * axes.forward
        point += side * axes.right
        point += aim.z * axes.up
        let blow = Hit(
            from: number, at: point, along: point - engine[enemy].state.origin, damage: damage,
            knockback: knockback / 2, options: .hasNoKnockback, cause: .hit)
        try hurt(target, by: blow, in: &engine)
        guard engine[target].flags.contains(.monster) || isPlayer(target) else { return false }
        push(enemy, awayFrom: point, by: knockback, in: engine)
        return true
    }

    /// Pushes the victim of a blow away.
    ///
    /// - Parameters:
    ///   - number: The victim.
    ///   - point: Where the blow hit.
    ///   - knockback: How hard it pushes.
    ///   - engine: What the game can ask of the server.
    private mutating func push(
        _ number: EntityNumber, awayFrom point: SIMD3<Float>, by knockback: Int32,
        in engine: borrowing some GameEngine
    ) {
        var direction = engine[number].absoluteBox.minimum + 0.5 * engine[number].size - point
        direction.normalize()
        self[number].velocity += Float(knockback) * direction
        if self[number].velocity.z > 0 { self[number].ground = nil }
    }

    /// Lets a monster dodge a shot that takes a while to arrive (`check_dodge`).
    ///
    /// - Parameters:
    ///   - number: Who fires. Only the shots of players are dodged.
    ///   - start: Where the shot begins.
    ///   - direction: Where it flies.
    ///   - speed: How fast.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func letMonsterDodge(
        shotOf number: EntityNumber, from start: SIMD3<Float>, along direction: SIMD3<Float>, speed: Int32,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        guard isPlayer(number) else { return }
        // In an easy game monsters dodge only one shot of four.
        if engine.value(of: "skill") == 0, Double(random.unitValue()) > 0.25 { return }
        let end = start + 8192 * direction
        let hit = Self.trace(from: start, to: end, passing: number, .shotMask, in: &engine)
        guard let target = hit.entity, engine[target].flags.contains(.monster), self[target].health > 0,
            let kind = monster(target), isInFront(engine[number].state.origin, of: target, in: engine)
        else { return }
        let time = ((hit.trace.end - start).length - engine[target].box.maximum.x) / Float(speed)
        try kind.dodge(target, shotOf: number, after: time, world: &self, engine: &engine)
    }
}
