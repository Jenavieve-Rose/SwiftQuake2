// SPDX-License-Identifier: GPL-2.0-or-later
// trace_t and csurface_t of id's game/q_shared.h.
public import Quake2Foundation

/// The surface that a trace hit (`csurface_t`).
public struct TraceSurface: Sendable, Hashable {
    /// The position of the surface's texture in the map's list, which has its name.
    ///
    /// It is `nil` for a brush side without a texture, for a monster's box and for a trace that hit nothing.
    public let texture: Int?

    /// How the surface looks and feels.
    public let flags: SurfaceFlags

    /// The strength of the light that the surface gives, if it gives any.
    public let value: Int

    /// The surface of everything that has none of its own (`nullsurface`).
    public static let none = TraceSurface(texture: nil, flags: [], value: 0)

    /// Creates a surface.
    ///
    /// - Parameters:
    ///   - texture: The position of its texture, or `nil`.
    ///   - flags: How it looks and feels.
    ///   - value: The strength of its light.
    public init(texture: Int?, flags: SurfaceFlags, value: Int) {
        self.texture = texture
        self.flags = flags
        self.value = value
    }
}

/// How far something got on its way through a map, and what stopped it (`trace_t`).
///
/// ```swift
/// let trace = map.trace(query, using: &workspace)
/// if trace.fraction < 1, !trace.surface.flags.contains(.sky) { leaveMark(at: trace.end, facing: trace.normal) }
/// ```
public struct TraceResult: Sendable, Hashable {
    /// Whether the whole way lies in something solid, so that there was no way out.
    ///
    /// ``normal`` means nothing then.
    public var isAllSolid = false

    /// Whether the way begins in something solid.
    public var startsSolid = false

    /// The part of the way that is free: 1 if nothing was hit.
    public var fraction: Float = 1

    /// The place where the trace ended.
    public var end: SIMD3<Float>

    /// The direction that the surface that was hit faces, or zero.
    public var normal = SIMD3<Float>.zero

    /// The surface that was hit.
    public var surface = TraceSurface.none

    /// What the thing that was hit is made of.
    public var contents: Contents = []

    /// Creates the result of a trace that hit nothing.
    ///
    /// - Parameter end: The place where it ended.
    public init(reaching end: SIMD3<Float>) {
        self.end = end
    }
}
