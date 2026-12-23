// SPDX-License-Identifier: GPL-2.0-or-later
// fire_lead, fire_bullet, fire_shotgun and check_dodge of id's game/g_weapon.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// A shot that hits at once: a bullet or a pellet (the arguments of `fire_lead`).
///
/// ```swift
/// let bullet = Bullet(damage: 8, knockback: 2, spread: Bullet.bulletSpread, cause: .machineGun)
/// try world.fire(bullet, from: player, at: muzzle, along: &forward, in: &engine)
/// ```
struct Bullet {
    /// How far bullets stray to the side and up (`DEFAULT_BULLET_HSPREAD` and `DEFAULT_BULLET_VSPREAD`).
    static let bulletSpread = SIMD2<Int32>(300, 500)

    /// How far the pellets of the super shotgun stray (`DEFAULT_SHOTGUN_HSPREAD` and `DEFAULT_SHOTGUN_VSPREAD`).
    static let pelletSpread = SIMD2<Int32>(1000, 500)

    /// How far a shot flies.
    static let range: Float = 8192

    /// How much health it costs.
    var damage: Int32

    /// How hard it pushes.
    var knockback: Int32

    /// How far it can stray to the side and up over its whole ``range``.
    var spread: SIMD2<Int32>

    /// What it looks like where it hits a wall.
    var impact = TemporaryEntity.Kind.gunshot

    /// What the message about a death says.
    var cause: CauseOfDeath
}

extension GameWorld {
    /// Fires a bullet or a pellet, which hits at once (`fire_lead`).
    ///
    /// - Parameters:
    ///   - bullet: What is fired.
    ///   - number: Who fires it.
    ///   - start: Where it begins.
    ///   - direction: Where it is aimed.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fire(
        _ bullet: Bullet, from number: EntityNumber, at start: SIMD3<Float>, along direction: inout SIMD3<Float>,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        var waterStart: SIMD3<Float>?
        let origin = engine[number].state.origin
        var hit = Self.trace(from: origin, to: start, passing: number, .shotMask, in: &engine)
        if !(hit.trace.fraction < 1) {
            var end = strayedEnd(of: bullet, from: start, along: direction, spreadFactor: 1)
            var mask: Contents = [.shotMask, .waterMask]
            if !engine.contents(at: start).isDisjoint(with: .waterMask) {
                waterStart = start
                mask.subtract(.waterMask)
            }
            hit = Self.trace(from: start, to: end, passing: number, mask, in: &engine)
            if !hit.trace.contents.isDisjoint(with: .waterMask) {
                let surface = hit.trace.end
                waterStart = surface
                if start != surface {
                    showSplash(of: hit.trace, in: &engine)
                    // Water turns the bullet from its course.
                    end = strayedEnd(of: bullet, from: surface, along: end - start, spreadFactor: 2)
                }
                hit = Self.trace(from: surface, to: end, passing: number, .shotMask, in: &engine)
            }
        }
        try land(bullet, hit, from: number, along: &direction, in: &engine)
        if let waterStart { showBubbles(from: waterStart, to: hit, in: &engine) }
    }

    /// Follows a straight line through the map and everything in it.
    ///
    /// - Parameters:
    ///   - start: Where the line begins.
    ///   - end: Where it ends if nothing is in its way.
    ///   - passed: An entity through which it passes, or `nil`.
    ///   - mask: What stops it.
    ///   - engine: What the game can ask of the server.
    /// - Returns: How far it got, and what it hit.
    static func trace(
        from start: SIMD3<Float>, to end: SIMD3<Float>, passing passed: EntityNumber?, _ mask: Contents,
        in engine: inout some GameEngine
    ) -> MovementContact<EntityNumber> {
        engine.trace(TraceQuery(from: start, to: end, box: .point, mask: mask), passing: passed)
    }

    /// Returns where a shot ends that strays from its aim by chance.
    ///
    /// - Parameters:
    ///   - bullet: The shot.
    ///   - start: Where it begins.
    ///   - direction: Where it is aimed.
    ///   - spreadFactor: How many times as far as usual it strays.
    /// - Returns: The end.
    private mutating func strayedEnd(
        of bullet: Bullet, from start: SIMD3<Float>, along direction: SIMD3<Float>, spreadFactor: Double
    ) -> SIMD3<Float> {
        let axes = AngleAxes(angles: direction.directionAngles)
        let right = Float(random.signedValue() * Double(bullet.spread.x) * spreadFactor)
        let up = Float(random.signedValue() * Double(bullet.spread.y) * spreadFactor)
        return start + Bullet.range * axes.forward + right * axes.right + up * axes.up
    }

    /// Shows a splash where a shot enters a liquid.
    ///
    /// - Parameters:
    ///   - trace: Where it enters which liquid.
    ///   - engine: What the game can ask of the server.
    private func showSplash(of trace: TraceResult, in engine: inout some GameEngine) {
        // The numbers of id's splashes: blue water, brown water, slime and lava (`SPLASH_`).
        let color: UInt8
        if trace.contents.contains(.water) {
            color = engine.textureName(of: trace.surface) == "*brwater" ? 3 : 2
        } else if trace.contents.contains(.slime) {
            color = 4
        } else if trace.contents.contains(.lava) {
            color = 5
        } else {
            return
        }
        var splash = TemporaryEntity(.splash)
        splash.count = 8
        splash.position = trace.end
        splash.direction = trace.normal
        splash.color = color
        engine.send(.temporaryEntity(splash), to: .withinSight(of: trace.end), isReliable: false)
    }

    /// Lets a shot hurt what it hit, or leave a mark on the wall.
    ///
    /// - Parameters:
    ///   - bullet: The shot.
    ///   - hit: What it hit.
    ///   - number: Who fired it.
    ///   - direction: Where it was aimed.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func land(
        _ bullet: Bullet, _ hit: MovementContact<EntityNumber>, from number: EntityNumber,
        along direction: inout SIMD3<Float>, in engine: inout some GameEngine
    ) throws(EngineError) {
        let trace = hit.trace
        guard !trace.surface.flags.contains(.sky), trace.fraction < 1 else { return }
        let target = hit.entity ?? .world
        if self[target].vulnerability != .none {
            let blow = Hit(
                from: number, at: trace.end, along: direction, normal: trace.normal, damage: bullet.damage,
                knockback: bullet.knockback, options: .isBullet, cause: bullet.cause)
            try hurt(target, by: blow, in: &engine)
            direction.normalize()
        } else if !engine.textureName(of: trace.surface).hasPrefix("sky") {
            showHit(bullet.impact, at: trace.end, normal: trace.normal, in: &engine)
            try makeNoise(.impact, by: number, at: trace.end, in: &engine)
        }
    }

    /// Shows the bubbles that a shot leaves behind in a liquid.
    ///
    /// - Parameters:
    ///   - start: Where the shot was first in the liquid.
    ///   - hit: What it hit.
    ///   - engine: What the game can ask of the server.
    private func showBubbles(
        from start: SIMD3<Float>, to hit: MovementContact<EntityNumber>, in engine: inout some GameEngine
    ) {
        var direction = hit.trace.end - start
        direction.normalize()
        var end = hit.trace.end + -2 * direction
        if engine.contents(at: end).isDisjoint(with: .waterMask) {
            // The shot has left the liquid again, so the bubbles end at its surface.
            end = Self.trace(from: end, to: start, passing: hit.entity, .waterMask, in: &engine).trace.end
        }
        var bubbles = TemporaryEntity(.bubbleTrail)
        bubbles.position = start
        bubbles.end = end
        let middle = (start + end) * 0.5
        engine.send(.temporaryEntity(bubbles), to: .withinSight(of: middle), isReliable: false)
    }

    /// Lets a monster dodge a shot that takes a while to arrive (`check_dodge`).
    ///
    /// The monsters themselves come with Phase 9. Until then only the random number is taken, on which later ones
    /// depend.
    ///
    /// - Parameters:
    ///   - number: Who fires. Only the shots of players are dodged.
    ///   - engine: What the game can ask of the server.
    mutating func letMonsterDodge(shotOf number: EntityNumber, in engine: borrowing some GameEngine) {
        // In an easy game monsters dodge only one shot of four.
        guard isPlayer(number), engine.value(of: "skill") == 0 else { return }
        _ = random.next()
    }
}
