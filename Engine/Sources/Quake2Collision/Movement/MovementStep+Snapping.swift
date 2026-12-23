// SPDX-License-Identifier: GPL-2.0-or-later
// PM_GoodPosition, PM_SnapPosition and PM_InitialSnapPosition of id's qcommon/pmove.c.
import Quake2Foundation

extension MovementStep {
    /// Brings the place and the speed into the whole numbers of the network, at a place that is free
    /// (`PM_SnapPosition`).
    ///
    /// - Parameter world: What the player can bump into.
    mutating func snap(in world: inout World) {
        var base = SIMD3<Int16>.zero
        var away = SIMD3<Int16>.zero
        for axis in 0..<3 {
            result.state.velocity[axis] = Self.eighths(velocity[axis])
            base[axis] = Self.eighths(origin[axis])
            let isExact = Float(base[axis]) * MovementRules.networkStep == origin[axis]
            away[axis] = isExact ? 0 : origin[axis] >= 0 ? 1 : -1
        }
        // The nearest place towards zero first, then one axis at a time a step further out, z first.
        for axes in [0, 4, 1, 2, 3, 5, 6, 7] as InlineArray<8, Int> {
            var place = base
            for axis in 0..<3 where axes & 1 << axis != 0 { place[axis] &+= away[axis] }
            result.state.origin = place
            if isFree(place, in: &world) { return }
        }
        result.state.origin = previousOrigin
    }

    /// Looks for a free place close to where the game has put the player (`PM_InitialSnapPosition`).
    ///
    /// - Parameter world: What the player can bump into.
    mutating func snapStart(in world: inout World) {
        let base = result.state.origin
        let offsets: InlineArray<3, Int16> = [0, -1, 1]
        for z in 0..<3 {
            for y in 0..<3 {
                for x in 0..<3 {
                    let place = base &+ SIMD3(offsets[x], offsets[y], offsets[z])
                    result.state.origin = place
                    guard isFree(place, in: &world) else { continue }
                    origin = SIMD3<Float>(place) * MovementRules.networkStep
                    previousOrigin = place
                    return
                }
            }
        }
    }

    /// Returns whether the player's box fits at a place (`PM_GoodPosition`).
    ///
    /// - Parameters:
    ///   - place: The place, in eighths of a unit.
    ///   - world: What the player can bump into.
    /// - Returns: `true` if it does. A spectator fits anywhere.
    private func isFree(_ place: SIMD3<Int16>, in world: inout World) -> Bool {
        if result.state.kind == .spectator { return true }
        let origin = SIMD3<Float>(place) * MovementRules.networkStep
        return !world.trace(from: origin, to: origin, box: result.box).trace.isAllSolid
    }

    /// Returns a number in eighths, cut towards zero and to 16 bits.
    ///
    /// - Parameter value: The number.
    /// - Returns: The eighths, which start again from below when they don't fit (bug B-4.7).
    private static func eighths(_ value: Float) -> Int16 {
        Int16(truncatingIfNeeded: Int32(truncatingLikeX86: Double(value / MovementRules.networkStep)))
    }
}
