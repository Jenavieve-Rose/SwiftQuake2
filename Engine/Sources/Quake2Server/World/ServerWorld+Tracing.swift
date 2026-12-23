// SPDX-License-Identifier: GPL-2.0-or-later
// SV_PointContents, SV_HullForEntity, SV_ClipMoveToEntities and SV_Trace of id's server/sv_world.c.
public import Quake2Collision
public import Quake2Foundation
import Quake2Game
public import Quake2Networking

extension ServerWorld {
    /// Returns what there is at a point (`SV_PointContents`).
    ///
    /// - Parameter point: The point.
    /// - Returns: The contents of the map and of every solid entity there. A box counts as a monster.
    public mutating func contents(at point: SIMD3<Float>) -> Contents {
        var contents = map.contents(at: point)
        findCandidates(in: BoundingBox(from: point, to: point))
        for number in candidates {
            guard let shape = shape(of: number) else { continue }
            contents.formUnion(map.contents(at: point, in: shape, placedAt: placement(of: number)))
        }
        return contents
    }

    /// Sweeps a box through the map and everything solid in it (`SV_Trace`).
    ///
    /// ```swift
    /// let query = TraceQuery(from: muzzle, to: muzzle + forward * 8192, box: .point, mask: .shotMask)
    /// if world.trace(query, passing: shooter).entity != .world { … }
    /// ```
    ///
    /// - Parameters:
    ///   - query: The move.
    ///   - passed: An entity that isn't hit, nor is what it owns or what owns it; or `nil`.
    /// - Returns: How far the box got, and what it hit. As in id's code this is the map if nothing was hit.
    public mutating func trace(
        _ query: TraceQuery, passing passed: EntityNumber? = nil
    ) -> MovementContact<EntityNumber> {
        var result = MovementContact(trace: map.trace(query, using: &workspace), entity: EntityNumber.world)
        guard result.trace.fraction != 0 else { return result }
        findCandidates(in: query.reach)
        for number in candidates where !isPassed(number, by: passed, mask: query.mask) {
            if result.trace.isAllSolid { break }
            guard let shape = shape(of: number) else { continue }
            var trace = map.trace(query, against: shape, placedAt: placement(of: number), using: &workspace)
            if trace.isAllSolid || trace.startsSolid || trace.fraction < result.trace.fraction {
                trace.startsSolid = trace.startsSolid || result.trace.startsSolid
                result = MovementContact(trace: trace, entity: number)
            }
        }
        return result
    }

    /// Fills ``candidates`` with the solid entities that touch a box.
    ///
    /// - Parameter box: The box in the map.
    private mutating func findCandidates(in box: BoundingBox) {
        // Taken out for the search, so that filling the list doesn't copy it.
        var found = candidates
        candidates = []
        found.removeAll(keepingCapacity: true)
        collect(&found, in: box, of: .solid, limit: MessageLimits.entityCount)
        candidates = found
    }

    /// Returns whether a move goes through an entity.
    ///
    /// - Parameters:
    ///   - number: The entity in the way.
    ///   - passed: The entity that moves, or `nil`.
    ///   - mask: What stops the move.
    /// - Returns: `true` if the entity doesn't stop it.
    private func isPassed(_ number: EntityNumber, by passed: EntityNumber?, mask: Contents) -> Bool {
        if let passed {
            if number == passed || entity(self[number].owner) == passed || entity(self[passed].owner) == number {
                return true
            }
        }
        return self[number].flags.contains(.deadMonster) && !mask.contains(.deadMonster)
    }

    /// Returns the shape of a solid entity (`SV_HullForEntity`).
    ///
    /// One that should have a brush model but has none ends the level: ``failure`` is set. id's server quit the whole
    /// program (bug B-6.9).
    ///
    /// - Parameter number: The entity.
    /// - Returns: The shape, or `nil` if there is none.
    private mutating func shape(of number: EntityNumber) -> CollisionShape? {
        guard self[number].solidity == .brushModel else { return .box(self[number].box) }
        guard let model = brushModel(self[number].state.model) else {
            if failure == nil { failure = .drop("MOVETYPE_PUSH with a non bsp model") }
            return nil
        }
        return .model(model)
    }

    /// Returns where a solid entity is.
    ///
    /// - Parameter number: The entity.
    /// - Returns: Its place, and how it is turned if it has a brush model: boxes don't turn.
    private func placement(of number: EntityNumber) -> Placement {
        let isTurned = self[number].solidity == .brushModel
        return Placement(origin: self[number].state.origin, angles: isTurned ? self[number].state.angles : .zero)
    }
}

extension TraceQuery {
    /// The box around the whole move, one unit larger on each side (`SV_TraceBounds`).
    fileprivate var reach: BoundingBox {
        let low = start.replacing(with: end, where: end .<= start)
        let high = end.replacing(with: start, where: end .<= start)
        return BoundingBox(from: low + box.minimum - 1, to: high + box.maximum + 1)
    }
}
