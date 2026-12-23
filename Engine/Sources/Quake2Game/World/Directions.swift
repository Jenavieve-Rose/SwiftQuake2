// SPDX-License-Identifier: GPL-2.0-or-later
// vectoyaw, vectoangles, G_SetMovedir, G_ProjectSource and vtos of id's game/g_utils.c.
import Foundation
import Quake2Foundation

extension SIMD3<Float> {
    /// The direction in which the vector points on the map, in whole degrees (`vectoyaw`).
    var yaw: Float {
        // id asks for x first, whether or not y is 0 too.
        if x == 0 { return y > 0 ? 90 : y < 0 ? -90 : 0 }
        let degrees = Float(Int32(truncatingLikeX86: atan2(Double(y), Double(x)) * 180 / Double.pi))
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// The angles that look along the vector, in whole degrees (`vectoangles`).
    var directionAngles: SIMD3<Float> {
        if x == 0, y == 0 { return SIMD3(z > 0 ? -90 : -270, 0, 0) }
        // Unlike `yaw`, id turns the -90 of a vector along y into 270 here.
        let turn = x == 0 && y < 0 ? 270 : yaw
        let forward = Float(Double(x * x + y * y).squareRoot())
        var pitch = Float(Int32(truncatingLikeX86: atan2(Double(z), Double(forward)) * 180 / Double.pi))
        if pitch < 0 { pitch += 360 }
        return SIMD3(-pitch, turn, 0)
    }

    /// The direction that a map means by an entity's angles (`G_SetMovedir`).
    ///
    /// The turns -1 and -2 stand for up and down.
    var moveDirection: SIMD3<Float> {
        switch self {
        case SIMD3(0, -1, 0): SIMD3(0, 0, 1)
        case SIMD3(0, -2, 0): SIMD3(0, 0, -1)
        default: AngleAxes(angles: self).forward
        }
    }

    /// The vector as the console shows it, without fractions (`vtos`).
    var consoleText: String {
        let whole = [x, y, z].map { String(Int32(truncatingLikeX86: Double($0))) }
        return "(\(whole.joined(separator: " ")))"
    }

    /// Returns a point that is given by its distances in front, to the right and above (`G_ProjectSource`).
    ///
    /// - Parameters:
    ///   - distance: How far in front, to the right and above.
    ///   - axes: Where in front and to the right are.
    /// - Returns: The point.
    func projected(by distance: SIMD3<Float>, along axes: AngleAxes) -> SIMD3<Float> {
        var point = self + axes.forward * distance.x + axes.right * distance.y
        point.z += distance.z
        return point
    }
}
