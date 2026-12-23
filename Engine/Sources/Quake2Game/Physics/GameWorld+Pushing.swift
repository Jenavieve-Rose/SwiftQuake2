// SPDX-License-Identifier: GPL-2.0-or-later
// SV_Push and SV_Physics_Pusher of id's game/g_phys.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// Where an entity was before a mover pushed it (`pushed_t`).
private struct PushedEntity {
    /// The entity.
    let number: EntityNumber

    /// Where it was.
    let origin: SIMD3<Float>

    /// How it was turned.
    let angles: SIMD3<Float>

    /// How far a player's view was turned against the player's own, or `nil` for anything else.
    let viewTurn: Int16?
}

extension GameWorld {
    /// Moves a door, platform or train with everything on it, and all parts of its team (`SV_Physics_Pusher`).
    ///
    /// Either all parts move, or none does. Only then do they think.
    ///
    /// - Parameters:
    ///   - number: The first part of the team. The others wait for it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func runPusher(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard !self[number].flags.contains(.followsTeam) else { return }
        var pushed: [PushedEntity] = []
        var part: EntityNumber? = number
        while let mover = part {
            if self[mover].velocity != .zero || self[mover].angularVelocity != .zero {
                let move = Self.frameTime * self[mover].velocity
                let turn = Self.frameTime * self[mover].angularVelocity
                if let obstacle = try push(mover, by: move, turningBy: turn, pushed: &pushed, in: &engine) {
                    try holdTeam(of: number, blocked: mover, by: obstacle, in: &engine)
                    return
                }
            }
            part = engine.entity(self[mover].nextInTeam)
        }
        part = number
        while let mover = part {
            try runThink(mover, in: &engine)
            part = engine.entity(self[mover].nextInTeam)
        }
    }

    /// Lets a team wait for a frame because one of its parts was blocked.
    ///
    /// - Parameters:
    ///   - leader: The first part of the team.
    ///   - part: The part that was blocked.
    ///   - obstacle: What was in the way.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func holdTeam(
        of leader: EntityNumber, blocked part: EntityNumber, by obstacle: EntityNumber,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        var next: EntityNumber? = leader
        while let mover = next {
            if self[mover].nextThink > 0 {
                self[mover].nextThink = Float(Double(self[mover].nextThink) + LevelState.frameTime)
            }
            next = engine.entity(self[mover].nextInTeam)
        }
        if let action = self[part].blocked { try block(part, by: obstacle, action, in: &engine) }
    }

    /// Moves one part and what it pushes, or puts everything back (`SV_Push`).
    ///
    /// - Parameters:
    ///   - pusher: The part.
    ///   - distance: How far it moves, which is brought to eighths of a unit, as the clients get it.
    ///   - turn: How far it turns.
    ///   - pushed: What the team has moved in this frame, to which this part adds.
    ///   - engine: What the game can ask of the server.
    /// - Returns: What is in the way, or `nil` if the part has moved.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func push(
        _ pusher: EntityNumber, by distance: SIMD3<Float>, turningBy turn: SIMD3<Float>,
        pushed: inout [PushedEntity], in engine: inout some GameEngine
    ) throws(EngineError) -> EntityNumber? {
        let move = Self.inEighths(distance)
        let end = engine[pusher].absoluteBox.offset(by: move)
        let axes = AngleAxes(angles: SIMD3<Float>.zero - turn)
        pushed.append(record(of: pusher, in: engine))
        engine[pusher].state.origin += move
        engine[pusher].state.angles += turn
        engine.link(pusher)
        for index in 1..<max(1, engine.entityCount) {
            guard let other = EntityNumber(index), isInWay(other, of: pusher, at: end, in: &engine) else { continue }
            let isRider = engine.entity(self[other].ground) == pusher
            if self[pusher].movement == .push || isRider {
                pushed.append(record(of: other, in: engine))
                carry(other, with: pusher, by: move, turningBy: turn, axes: axes, in: &engine)
                if !isRider { self[other].ground = nil }
                if !isStuck(other, in: &engine) {
                    engine.link(other)
                    continue
                }
                // What rides along may stay behind if it fits there.
                engine[other].state.origin -= move
                if !isStuck(other, in: &engine) {
                    if let viewTurn = pushed.removeLast().viewTurn {
                        engine[player: other]?.state.movement.angleOffsets.y = viewTurn
                    }
                    continue
                }
            }
            for earlier in pushed.reversed() { putBack(earlier, in: &engine) }
            return other
        }
        for entry in pushed.reversed() { try touchTriggers(with: entry.number, in: &engine) }
        return nil
    }

    /// Returns a way in whole eighths of a unit.
    ///
    /// - Parameter distance: The way.
    /// - Returns: The nearest one that the clients can be told.
    private static func inEighths(_ distance: SIMD3<Float>) -> SIMD3<Float> {
        var result = distance
        for axis in 0..<3 {
            let eighths = Float(Double(distance[axis]) * 8)
            let rounded = Float(Double(eighths) + (eighths > 0 ? 0.5 : -0.5))
            result[axis] = Float(0.125 * Double(Int32(truncatingLikeX86: Double(rounded))))
        }
        return result
    }

    /// Returns whether a mover has to deal with an entity.
    ///
    /// - Parameters:
    ///   - other: The entity.
    ///   - pusher: The mover, which is already at its new place.
    ///   - box: The mover's box at its new place.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the entity rides on the mover, or if the mover now is where the entity is.
    private func isInWay(
        _ other: EntityNumber, of pusher: EntityNumber, at box: BoundingBox, in engine: inout some GameEngine
    ) -> Bool {
        guard engine[other].isInUse else { return false }
        switch self[other].movement {
        case .push, .stop, .none, .noClip: return false
        case .walk, .step, .fly, .toss, .flyMissile, .bounce: break
        }
        guard engine.isLinked(other) else { return false }
        if engine.entity(self[other].ground) == pusher { return true }
        let own = engine[other].absoluteBox
        for axis in 0..<3 where own.minimum[axis] >= box.maximum[axis] || own.maximum[axis] <= box.minimum[axis] {
            return false
        }
        return isStuck(other, in: &engine)
    }

    /// Moves an entity as a mover carries it, around the mover's origin if it turns.
    ///
    /// - Parameters:
    ///   - other: The entity.
    ///   - pusher: The mover.
    ///   - move: How far the mover moved.
    ///   - turn: How far it turned.
    ///   - axes: The axes of the turn backwards.
    ///   - engine: What the game can ask of the server.
    private func carry(
        _ other: EntityNumber, with pusher: EntityNumber, by move: SIMD3<Float>, turningBy turn: SIMD3<Float>,
        axes: AngleAxes, in engine: inout some GameEngine
    ) {
        engine[other].state.origin += move
        if let viewTurn = engine[player: other]?.state.movement.angleOffsets.y {
            // id's code added the degrees to a number that counts 65,536ths of a circle (bug B-7.11).
            let steps = Int32(truncatingLikeX86: Double(turn.y * 65536 / 360))
            engine[player: other]?.state.movement.angleOffsets.y = viewTurn &+ Int16(truncatingIfNeeded: steps)
        }
        let offset = engine[other].state.origin - engine[pusher].state.origin
        let turned = SIMD3(offset.dot(axes.forward), -offset.dot(axes.right), offset.dot(axes.up))
        engine[other].state.origin += turned - offset
    }

    /// Notes where an entity is before it is pushed.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The note.
    private func record(of number: EntityNumber, in engine: borrowing some GameEngine) -> PushedEntity {
        let state = engine[number].state
        return PushedEntity(
            number: number, origin: state.origin, angles: state.angles,
            viewTurn: engine[player: number]?.state.movement.angleOffsets.y)
    }

    /// Puts an entity back where it was.
    ///
    /// - Parameters:
    ///   - entry: The note of where it was.
    ///   - engine: What the game can ask of the server.
    private func putBack(_ entry: PushedEntity, in engine: inout some GameEngine) {
        engine[entry.number].state.angles = entry.angles
        if let viewTurn = entry.viewTurn { engine[player: entry.number]?.state.movement.angleOffsets.y = viewTurn }
        engine.move(entry.number, to: entry.origin)
    }
}
