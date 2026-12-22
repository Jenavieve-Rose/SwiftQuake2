// SPDX-License-Identifier: GPL-2.0-or-later
// The angle functions of id's game/q_shared.c.
import Foundation

/// Functions on angles in degrees, in id's order of evaluation.
///
/// ```swift
/// Angle.interpolated(from: 350, to: 10, fraction: 0.5)  // 360, the short way round
/// ```
public enum Angle {
    /// Returns an angle between two others, along the shorter way (`LerpAngle`).
    ///
    /// - Parameters:
    ///   - start: The angle at fraction 0.
    ///   - end: The angle at fraction 1. It may differ from the start by up to 540 degrees.
    ///   - fraction: How far to go from the start to the end.
    /// - Returns: The angle, which can lie outside 0 to 360.
    public static func interpolated(from start: Float, to end: Float, fraction: Float) -> Float {
        var target = end
        if target - start > 180 { target -= 360 }
        if target - start < -180 { target += 360 }
        return start + fraction * (target - start)
    }

    /// Returns an angle brought into one turn, in steps of 1/65,536 of a turn (`anglemod`).
    ///
    /// - Parameter angle: Any angle. One too large to count in steps gives 0, as on x86.
    /// - Returns: The angle, from 0 up to but not including 360.
    public static func wrapped(_ angle: Float) -> Float {
        let steps = Int32(truncatingLikeX86: Double(angle) * (65536 / 360.0)) & 65535
        return Float((360.0 / 65536) * Double(steps))
    }
}

/// The directions that a view or an entity faces, from its three angles (`AngleVectors`).
///
/// ```swift
/// let axes = AngleAxes(angles: SIMD3(0, 90, 0))
/// let muzzle = origin + axes.forward * 24
/// ```
public struct AngleAxes: Sendable, Hashable {
    /// The direction ahead.
    public let forward: SIMD3<Float>

    /// The direction to the right.
    public let right: SIMD3<Float>

    /// The direction overhead.
    public let up: SIMD3<Float>

    /// Creates the directions for three angles.
    ///
    /// - Parameter angles: Pitch, yaw and roll in degrees. A positive pitch looks down.
    public init(angles: SIMD3<Float>) {
        /// Returns the sine and cosine of an angle, rounded where C rounds them.
        ///
        /// - Parameter degrees: The angle.
        /// - Returns: The sine and the cosine.
        func sineAndCosine(_ degrees: Float) -> (sine: Float, cosine: Float) {
            let radians = Double(Float(Double(degrees) * (Double.pi * 2 / 360)))
            return (Float(sin(radians)), Float(cos(radians)))
        }
        let pitch = sineAndCosine(angles.x)
        let yaw = sineAndCosine(angles.y)
        let roll = sineAndCosine(angles.z)

        forward = SIMD3(pitch.cosine * yaw.cosine, pitch.cosine * yaw.sine, -pitch.sine)
        let rightTilt = -1 * roll.sine * pitch.sine
        let rightTurn = -1 * roll.cosine
        right = SIMD3(
            rightTilt * yaw.cosine + rightTurn * -yaw.sine,
            rightTilt * yaw.sine + rightTurn * yaw.cosine,
            -1 * roll.sine * pitch.cosine)
        let upTilt = roll.cosine * pitch.sine
        up = SIMD3(
            upTilt * yaw.cosine + -roll.sine * -yaw.sine,
            upTilt * yaw.sine + -roll.sine * yaw.cosine,
            roll.cosine * pitch.cosine)
    }
}
