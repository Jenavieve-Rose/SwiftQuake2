// SPDX-License-Identifier: GPL-2.0-or-later
// M_CheckGround, M_CatagorizePosition and M_droptofloor of id's game/g_monster.c, and M_CheckBottom of m_move.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The highest step that can be climbed (`STEPSIZE`).
    static let stepHeight: Float = 18

    /// Looks for the ground just below an entity (`M_CheckGround`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func checkGround(of number: EntityNumber, in engine: inout some GameEngine) {
        guard self[number].flags.isDisjoint(with: [.swims, .flies]) else { return }
        if self[number].velocity.z > 100 {
            self[number].ground = nil
            return
        }
        let start = engine[number].state.origin
        let end = SIMD3(start.x, start.y, start.z - 0.25)
        let query = TraceQuery(from: start, to: end, box: engine[number].box, mask: .monsterSolidMask)
        let hit = engine.trace(query, passing: number)
        if Double(hit.trace.normal.z) < 0.7, !hit.trace.startsSolid {
            self[number].ground = nil
            return
        }
        guard !hit.trace.startsSolid, !hit.trace.isAllSolid else { return }
        engine[number].state.origin = hit.trace.end
        stand(number, on: hit.entity ?? .world, in: engine)
        self[number].velocity.z = 0
    }

    /// Notes in which liquid an entity is, and how deep (`M_CatagorizePosition`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func checkDepth(of number: EntityNumber, in engine: inout some GameEngine) {
        var point = engine[number].state.origin
        point.z = point.z + engine[number].box.minimum.z + 1
        let contents = engine.contents(at: point)
        guard !contents.isDisjoint(with: .waterMask) else {
            self[number].liquidDepth = 0
            self[number].liquid = []
            return
        }
        self[number].liquid = contents
        self[number].liquidDepth = 1
        for height: Float in [26, 22] {
            point.z += height
            guard !engine.contents(at: point).isDisjoint(with: .waterMask) else { return }
            self[number].liquidDepth += 1
        }
    }

    /// Lets an entity sink to the floor below it (`M_droptofloor`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func settleOnFloor(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].state.origin.z += 1
        let start = engine[number].state.origin
        let end = SIMD3(start.x, start.y, start.z - 256)
        let query = TraceQuery(from: start, to: end, box: engine[number].box, mask: .monsterSolidMask)
        let trace = engine.trace(query, passing: number).trace
        guard trace.fraction != 1, !trace.isAllSolid else { return }
        engine.move(number, to: trace.end)
        checkGround(of: number, in: &engine)
        checkDepth(of: number, in: &engine)
    }

    /// Returns whether the whole bottom of an entity is on the ground or on steps (`M_CheckBottom`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if one of its corners hangs over an edge.
    func standsFirmly(_ number: EntityNumber, in engine: inout some GameEngine) -> Bool {
        let box = engine[number].box.offset(by: engine[number].state.origin)
        let corners = [box.minimum.x, box.maximum.x].flatMap { x in
            [box.minimum.y, box.maximum.y].map { SIMD2(x, $0) }
        }
        let isSolid = corners.allSatisfy { engine.contents(at: SIMD3($0, box.minimum.z - 1)) == .solid }
        if isSolid { return true }
        let depth = box.minimum.z - 2 * Self.stepHeight
        let middle = SIMD2(
            Float(Double(box.minimum.x + box.maximum.x) * 0.5), Float(Double(box.minimum.y + box.maximum.y) * 0.5))
        guard let height = floor(below: SIMD3(middle, box.minimum.z), to: depth, passing: number, in: &engine) else {
            return false
        }
        return corners.allSatisfy { corner in
            let start = SIMD3(corner, box.minimum.z)
            guard let own = floor(below: start, to: depth, passing: number, in: &engine) else { return false }
            return height - own <= Self.stepHeight
        }
    }

    /// Returns how high the floor is below a point.
    ///
    /// - Parameters:
    ///   - point: The point.
    ///   - depth: The height at which the search ends.
    ///   - number: The entity that isn't a floor.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The height, or `nil` if there is no floor.
    private func floor(
        below point: SIMD3<Float>, to depth: Float, passing number: EntityNumber, in engine: inout some GameEngine
    ) -> Float? {
        let end = SIMD3(point.x, point.y, depth)
        let query = TraceQuery(from: point, to: end, box: .point, mask: .monsterSolidMask)
        let trace = engine.trace(query, passing: number).trace
        return trace.fraction == 1 ? nil : trace.end.z
    }
}
