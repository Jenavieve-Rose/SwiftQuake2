// SPDX-License-Identifier: GPL-2.0-or-later
// dface_t, dedge_t and texinfo_t of id's qcommon/qfiles.h.
public import Quake2Foundation

/// A surface that is drawn (`dface_t`).
public struct BSPFace: Sendable, Hashable {
    /// The style that marks an unused place in ``styles``.
    public static let noStyle: UInt8 = 255

    /// The position of the plane in ``BSPFile/planes``.
    public let plane: Int

    /// A Boolean value that indicates whether the face looks against its plane's normal.
    public let isOnBack: Bool

    /// The positions in ``BSPFile/surfaceEdges`` of the edges around the face.
    public let edges: Range<Int>

    /// The position in ``BSPFile/textures`` of the face's texture.
    public let texture: Int

    /// The styles of up to four lights that shine on the face, such as steady or flickering.
    public let styles: SIMD4<UInt8>

    /// The position in ``BSPFile/lighting`` of the face's first light, or `nil` for a face without any.
    public let lightOffset: Int?

    /// The number of lights that shine on the face: the styles in front of the first ``noStyle``.
    public var lightCount: Int {
        styles.indices.first { styles[$0] == Self.noStyle } ?? styles.scalarCount
    }
}

/// A line between two corners (`dedge_t`).
public struct BSPEdge: Sendable, Hashable {
    /// The position in ``BSPFile/vertices`` of the line's start.
    public let start: Int

    /// The position in ``BSPFile/vertices`` of the line's end.
    public let end: Int
}

/// How a texture lies on a surface (`texinfo_t`).
public struct BSPTexture: Sendable, Hashable {
    /// The direction in which the texture's columns count up, with the shift as the last number.
    public let horizontal: SIMD4<Float>

    /// The direction in which the texture's rows count up, with the shift as the last number.
    public let vertical: SIMD4<Float>

    /// How the surface looks and feels.
    public let flags: SurfaceFlags

    /// The strength of the light that the surface gives, if it gives any.
    public let value: Int

    /// The texture's name without its folder and extension, such as `e1u1/floor1_1`.
    public let name: String

    /// The position in ``BSPFile/textures`` of the next picture of an animation, or `nil` for a still texture.
    public let next: Int?

    /// Returns the place in the texture that lies at a point of the map.
    ///
    /// - Parameter point: The point.
    /// - Returns: The column and the row, which can lie outside the texture: it repeats.
    public func coordinates(at point: SIMD3<Float>) -> SIMD2<Float> {
        SIMD2(
            point.x * horizontal.x + point.y * horizontal.y + point.z * horizontal.z + horizontal.w,
            point.x * vertical.x + point.y * vertical.y + point.z * vertical.z + vertical.w)
    }
}
