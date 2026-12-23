// SPDX-License-Identifier: GPL-2.0-or-later
// What the reference's program refcollision adds to a digest, and the boxes that it moves.
import Quake2Collision
import Quake2Foundation
import Quake2TestSupport

extension CaptureDigest {
    /// Adds what a trace gave.
    ///
    /// - Parameters:
    ///   - trace: The result.
    ///   - names: The names of the map's surfaces, by their texture.
    mutating func add(_ trace: TraceResult, names: [[UInt8]]) {
        add(trace.isAllSolid)
        add(trace.startsSolid)
        add(trace.fraction)
        add(trace.end)
        add(trace.normal)
        if let texture = trace.surface.texture { add(names[texture]) }
        add(trace.surface.flags.rawValue)
        add(trace.surface.value)
        add(trace.contents.rawValue)
    }
}

/// The places and boxes of the reference's program, which come from the same generator.
extension SeededGenerator {
    /// Returns a point in a box.
    ///
    /// - Parameter box: The box.
    /// - Returns: The point.
    mutating func point(in box: BoundingBox) -> SIMD3<Float> {
        let x = number(from: box.minimum.x, to: box.maximum.x)
        let y = number(from: box.minimum.y, to: box.maximum.y)
        let z = number(from: box.minimum.z, to: box.maximum.z)
        return SIMD3(x, y, z)
    }

    /// Returns a box to move (`random_box`).
    ///
    /// - Returns: A point, the box of something in the game, or one of any size.
    mutating func box() -> BoundingBox {
        switch number(below: 7) {
        case 0, 1: return .point
        case 2: return BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
        case 3: return BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 4))
        case 4: return BoundingBox(from: SIMD3(-32, -32, -24), to: SIMD3(32, 32, 32))
        case 5: return BoundingBox(from: .zero, to: SIMD3(16, 16, 16))
        default:
            let minimum = vector(from: -64, to: 0)
            return BoundingBox(from: minimum, to: vector(from: 0, to: 64))
        }
    }
}
