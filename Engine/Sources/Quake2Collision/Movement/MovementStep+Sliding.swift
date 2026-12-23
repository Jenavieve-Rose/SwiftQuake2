// SPDX-License-Identifier: GPL-2.0-or-later
// PM_ClipVelocity, PM_StepSlideMove_ and PM_StepSlideMove of id's qcommon/pmove.c.
import Quake2Foundation

/// The surfaces that a player has hit since the last bit of progress (`planes`).
private struct HitSurfaces {
    /// Their normals.
    private var normals = InlineArray<5, SIMD3<Float>>(repeating: .zero)

    /// How many there are.
    private var count = 0

    /// Forgets all of them.
    mutating func removeAll() {
        count = 0
    }

    /// Adds a surface.
    ///
    /// - Parameter normal: The direction that it faces.
    /// - Returns: `false` if there are too many already.
    mutating func append(_ normal: SIMD3<Float>) -> Bool {
        guard count < normals.count else { return false }
        normals[count] = normal
        count += 1
        return true
    }

    /// Turns a speed so that it leads into none of the surfaces.
    ///
    /// - Parameter velocity: The speed.
    /// - Returns: `false` if no direction is left.
    func redirect(_ velocity: inout SIMD3<Float>) -> Bool {
        for index in 0..<count {
            velocity = MovementRules.clip(velocity, at: normals[index])
            if leadsIntoNone(velocity, but: index) { return true }
        }
        // Only the crease between two surfaces is left.
        guard count == 2 else { return false }
        let crease = normals[0].cross(normals[1])
        velocity = crease * crease.dot(velocity)
        return true
    }

    /// Returns whether a speed leads into none of the surfaces.
    ///
    /// - Parameters:
    ///   - velocity: The speed.
    ///   - skipped: The position of the surface that doesn't count.
    /// - Returns: `true` if it leads into none.
    private func leadsIntoNone(_ velocity: SIMD3<Float>, but skipped: Int) -> Bool {
        for index in 0..<count where index != skipped && velocity.dot(normals[index]) < 0 { return false }
        return true
    }
}

extension MovementRules {
    /// Takes the part of a speed that leads into a surface away (`PM_ClipVelocity`).
    ///
    /// - Parameters:
    ///   - velocity: The speed.
    ///   - normal: The direction that the surface faces.
    /// - Returns: The speed along the surface.
    static func clip(_ velocity: SIMD3<Float>, at normal: SIMD3<Float>) -> SIMD3<Float> {
        let back = velocity.dot(normal) * overbounce
        var clipped = velocity - normal * back
        for axis in 0..<3 where abs(Double(clipped[axis])) < stopEpsilon { clipped[axis] = 0 }
        return clipped
    }
}

extension MovementStep {
    /// Moves the player, who slides along what is in the way or walks up on it (`PM_StepSlideMove`).
    ///
    /// - Parameter world: What the player can bump into.
    mutating func stepAndSlide(in world: inout World) {
        let startOrigin = origin
        let startVelocity = velocity
        slide(in: &world)
        let lowOrigin = origin
        let lowVelocity = velocity

        var raised = startOrigin
        raised.z += MovementRules.stepHeight
        if world.trace(from: raised, to: raised, box: result.box).trace.isAllSolid { return }

        // The same once more from a step higher, and down again at the end.
        origin = raised
        velocity = startVelocity
        slide(in: &world)
        var below = origin
        below.z -= MovementRules.stepHeight
        let landing = world.trace(from: origin, to: below, box: result.box).trace
        if !landing.isAllSolid { origin = landing.end }

        let lowDistance = Self.flatDistanceSquared(from: startOrigin, to: lowOrigin)
        let highDistance = Self.flatDistanceSquared(from: startOrigin, to: origin)
        if lowDistance > highDistance || Double(landing.normal.z) < MovementRules.steepestGround {
            origin = lowOrigin
            velocity = lowVelocity
            return
        }
        // A player who walked along a slope keeps the speed up or down.
        velocity.z = lowVelocity.z
    }

    /// Returns the square of the distance between two places without their heights.
    ///
    /// - Parameters:
    ///   - start: A place.
    ///   - end: Another place.
    /// - Returns: The square of the distance.
    private static func flatDistanceSquared(from start: SIMD3<Float>, to end: SIMD3<Float>) -> Float {
        let way = end - start
        return way.x * way.x + way.y * way.y
    }

    /// Moves the player, who slides along what is in the way (`PM_StepSlideMove_`).
    ///
    /// - Parameter world: What the player can bump into.
    private mutating func slide(in world: inout World) {
        let firstVelocity = velocity
        var surfaces = HitSurfaces()
        var timeLeft = seconds
        for _ in 0..<MovementRules.bumpCount {
            let contact = world.trace(from: origin, to: origin + timeLeft * velocity, box: result.box)
            if contact.trace.isAllSolid {
                // Stuck in something: no speed downwards builds up, which would hurt later.
                velocity.z = 0
                return
            }
            if contact.trace.fraction > 0 {
                origin = contact.trace.end
                surfaces.removeAll()
            }
            if contact.trace.fraction == 1 { break }
            result.touched.append(contact.entity)
            timeLeft -= timeLeft * contact.trace.fraction

            guard surfaces.append(contact.trace.normal), surfaces.redirect(&velocity),
                velocity.dot(firstVelocity) > 0
            else {
                // Nothing is left, or the way back, which would only make the player tremble in a corner.
                velocity = .zero
                break
            }
        }
        if result.state.timer != 0 { velocity = firstVelocity }
    }
}
