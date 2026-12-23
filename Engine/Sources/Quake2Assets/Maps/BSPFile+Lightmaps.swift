// SPDX-License-Identifier: GPL-2.0-or-later
// CalcSurfaceExtents of id's ref_gl/gl_model.c and ref_soft/r_model.c.

extension BSPFile {
    /// Returns the corners of a face.
    ///
    /// - Parameter face: A face of this map.
    /// - Returns: The corners in the order of the face's edges.
    public func corners(of face: BSPFace) -> [SIMD3<Float>] {
        surfaceEdges[face.edges].map { number in
            let edge = edges[Int(number.magnitude)]
            return vertices[number >= 0 ? edge.start : edge.end]
        }
    }

    /// Returns the number of points at which the light on a face is given, across and down.
    ///
    /// The points lie 16 texture pixels apart (`CalcSurfaceExtents`).
    ///
    /// - Parameter face: A face of this map.
    /// - Returns: The size, or `nil` if the face has no corners or lies too far out to have one.
    public func lightmapSize(of face: BSPFace) -> SIMD2<Int>? {
        let texture = textures[face.texture]
        var minimum = SIMD2<Float>(repeating: .infinity)
        var maximum = SIMD2<Float>(repeating: -.infinity)
        for corner in corners(of: face) {
            let place = texture.coordinates(at: corner)
            minimum = minimum.replacing(with: place, where: place .< minimum)
            maximum = maximum.replacing(with: place, where: place .> maximum)
        }
        let first = (minimum / 16).rounded(.down)
        let last = (maximum / 16).rounded(.up)
        let size = last - first
        // Far beyond any map; a number that is infinite or not a number fails as well.
        let limit = Float(1 << 24)
        guard (0...limit).contains(size.x), (0...limit).contains(size.y), (-limit...limit).contains(first.x),
            (-limit...limit).contains(first.y)
        else { return nil }
        return SIMD2(Int(size.x) + 1, Int(size.y) + 1)
    }
}
