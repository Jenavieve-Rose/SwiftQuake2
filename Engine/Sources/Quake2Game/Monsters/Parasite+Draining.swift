// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_parasite.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension Parasite {
    /// Drains the enemy through the tongue, if the tongue can reach it (`parasite_drain_attack`).
    ///
    /// - Parameters:
    ///   - number: The parasite.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func drain(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(world[number].enemy) else { return }
        let axes = AngleAxes(angles: engine[number].state.angles)
        let start = engine[number].state.origin.projected(by: SIMD3(24, 0, 6), along: axes)
        guard canReach(enemy, from: start, engine: engine) else { return }
        let end = engine[enemy].state.origin
        let hit = GameWorld.trace(from: start, to: end, passing: number, .shotMask, in: &engine)
        guard hit.entity == enemy else { return }
        let damage: Int32
        if engine[number].state.frame == Picture.drain03 {
            damage = 5
            engine.play(Sound.impact, of: enemy, on: .automatic)
        } else {
            if engine[number].state.frame == Picture.drain04 {
                engine.play(Sound.suck, of: number, on: .weapon)
            }
            damage = 2
        }
        showTongue(of: number, from: start, to: end, engine: &engine)
        let blow = Hit(
            from: number, at: engine[enemy].state.origin, along: start - end, damage: damage,
            options: .hasNoKnockback, cause: .unknown)
        try world.hurt(enemy, by: blow, in: &engine)
    }

    /// Returns whether the tongue reaches the middle, the top or the bottom of the enemy.
    ///
    /// - Parameters:
    ///   - enemy: The enemy.
    ///   - start: Where the tongue begins.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if one of the three is near enough and not too steeply above or below.
    private static func canReach(
        _ enemy: EntityNumber, from start: SIMD3<Float>, engine: borrowing some GameEngine
    ) -> Bool {
        var end = engine[enemy].state.origin
        if isInReach(end, from: start) { return true }
        end.z = engine[enemy].state.origin.z + engine[enemy].box.maximum.z - 8
        if isInReach(end, from: start) { return true }
        end.z = engine[enemy].state.origin.z + engine[enemy].box.minimum.z + 8
        return isInReach(end, from: start)
    }

    /// Returns whether a point is near enough to the tongue and level enough (`parasite_drain_attack_ok`).
    ///
    /// - Parameters:
    ///   - end: The point.
    ///   - start: Where the tongue begins.
    /// - Returns: `true` if it is at most 256 units away and at most 30 degrees up or down.
    private static func isInReach(_ end: SIMD3<Float>, from start: SIMD3<Float>) -> Bool {
        let way = start - end
        guard way.length <= 256 else { return false }
        var pitch = way.directionAngles.x
        if pitch < -180 { pitch += 360 }
        return abs(pitch) <= 30
    }

    /// Shows the tongue to all who can see the parasite (`TE_PARASITE_ATTACK`).
    ///
    /// - Parameters:
    ///   - number: The parasite.
    ///   - start: Where the tongue begins.
    ///   - end: Where it ends.
    ///   - engine: What the game can ask of the server.
    private static func showTongue(
        of number: EntityNumber, from start: SIMD3<Float>, to end: SIMD3<Float>, engine: inout some GameEngine
    ) {
        var effect = TemporaryEntity(.parasiteAttack)
        effect.entity = number
        effect.position = start
        effect.end = end
        engine.send(.temporaryEntity(effect), to: .withinSight(of: engine[number].state.origin), isReliable: false)
    }
}
