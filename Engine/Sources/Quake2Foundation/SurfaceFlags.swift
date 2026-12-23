// SPDX-License-Identifier: GPL-2.0-or-later
// SURF_ of id's game/q_shared.h and qcommon/qfiles.h.

/// How a wall, floor or ceiling looks and feels (`SURF_`).
///
/// ```swift
/// if texture.flags.contains(.sky) { drawSky() }
/// ```
public struct SurfaceFlags: OptionSet, Sendable, Hashable {
    /// The set as id's bits.
    public let rawValue: Int32

    /// Creates a set from id's bits.
    ///
    /// Bits without a meaning are kept.
    ///
    /// - Parameter rawValue: The bits, as in a map or a texture.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// The surface gives light, as much as its value says.
    public static let light = SurfaceFlags(rawValue: 0x1)

    /// The surface is slippery.
    public static let slick = SurfaceFlags(rawValue: 0x2)

    /// The sky shows in the surface's place.
    public static let sky = SurfaceFlags(rawValue: 0x4)

    /// The surface moves like water.
    public static let warp = SurfaceFlags(rawValue: 0x8)

    /// The surface lets two thirds of the light behind it through.
    public static let translucent33 = SurfaceFlags(rawValue: 0x10)

    /// The surface lets one third of the light behind it through.
    public static let translucent66 = SurfaceFlags(rawValue: 0x20)

    /// The texture flows along the surface.
    public static let flowing = SurfaceFlags(rawValue: 0x40)

    /// The surface isn't drawn, and its texture isn't loaded.
    public static let noDraw = SurfaceFlags(rawValue: 0x80)
}
