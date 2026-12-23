// SPDX-License-Identifier: GPL-2.0-or-later
// SV_FlyMove of id's game/g_phys.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The most surfaces along which an entity slides at once (`MAX_CLIP_PLANES`).
    private static let planeLimit = 5

    /// Moves an entity for one frame, and lets it slide along what it hits (`SV_FlyMove`).
    ///
    /// id's function also says what was hit. No caller asks.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - mask: What stops it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func slide(
        _ number: EntityNumber, stoppedBy mask: Contents, in engine: inout some GameEngine
    ) throws(EngineError) {
        let first = self[number].velocity
        var original = first
        var planes: [SIMD3<Float>] = []
        var timeLeft = Self.frameTime
        self[number].ground = nil
        for _ in 0..<4 {
            let start = engine[number].state.origin
            let end = start + timeLeft * self[number].velocity
            let query = TraceQuery(from: start, to: end, box: engine[number].box, mask: mask)
            let hit = engine.trace(query, passing: number)
            if hit.trace.isAllSolid {
                self[number].velocity = .zero
                return
            }
            if hit.trace.fraction > 0 {
                engine[number].state.origin = hit.trace.end
                original = self[number].velocity
                planes.removeAll()
            }
            if hit.trace.fraction == 1 { return }
            let other = hit.entity ?? .world
            if Double(hit.trace.normal.z) > 0.7, engine[other].solidity == .brushModel {
                stand(number, on: other, in: engine)
            }
            try collide(number, with: other, hit.trace, in: &engine)
            guard engine[number].isInUse else { return }
            timeLeft -= timeLeft * hit.trace.fraction
            guard planes.count < Self.planeLimit else {
                self[number].velocity = .zero
                return
            }
            planes.append(hit.trace.normal)
            self[number].velocity = Self.velocity(along: planes, from: original, now: self[number].velocity)
            // A velocity that turns against the first one would make the entity tremble in a corner.
            if self[number].velocity.dot(first) <= 0 {
                self[number].velocity = .zero
                return
            }
        }
    }

    /// Returns a velocity that goes into none of some surfaces.
    ///
    /// - Parameters:
    ///   - planes: The directions in which the surfaces face.
    ///   - original: The velocity before the first of them was hit.
    ///   - current: The velocity now.
    /// - Returns: The velocity along one of the surfaces, along the edge between two, or 0.
    private static func velocity(
        along planes: [SIMD3<Float>], from original: SIMD3<Float>, now current: SIMD3<Float>
    ) -> SIMD3<Float> {
        for (index, plane) in planes.enumerated() {
            let candidate = clipped(original, by: plane, bounce: 1)
            let isFree = planes.enumerated().allSatisfy { other, normal in
                other == index || normal == plane || candidate.dot(normal) >= 0
            }
            if isFree { return candidate }
        }
        guard planes.count == 2 else { return .zero }
        let edge = planes[0].cross(planes[1])
        return edge * edge.dot(current)
    }
}
