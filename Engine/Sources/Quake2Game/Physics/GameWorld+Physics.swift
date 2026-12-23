// SPDX-License-Identifier: GPL-2.0-or-later
// G_RunEntity and the small functions of id's game/g_phys.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// Where one entity ran into another: the plane of the surface that was hit, and what the surface is.
///
/// ```swift
/// if let contact, contact.normal.z == 1 { crush(other) }
/// ```
public struct Contact: Sendable, Hashable {
    /// The direction in which the surface faces.
    public var normal: SIMD3<Float>

    /// What the surface is.
    public var surface: TraceSurface

    /// Creates a contact.
    ///
    /// - Parameters:
    ///   - normal: The direction in which the surface faces.
    ///   - surface: What the surface is.
    public init(normal: SIMD3<Float>, surface: TraceSurface) {
        self.normal = normal
        self.surface = surface
    }
}

extension GameWorld {
    /// Lets an entity think and move for one frame (`G_RunEntity`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func runEntity(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if let action = self[number].preThink { try think(number, action, in: &engine) }
        switch self[number].movement {
        case .push, .stop: try runPusher(number, in: &engine)
        case .none: try runThink(number, in: &engine)
        case .noClip: try runThroughEverything(number, in: &engine)
        case .step: try runStepping(number, in: &engine)
        case .toss, .bounce, .fly, .flyMissile: try runFlying(number, in: &engine)
        case .walk: throw .drop("SV_Physics: bad movetype \(MovementKind.walk.rawValue)")
        }
    }

    /// Does what an entity has planned, if its time has come (`SV_RunThink`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if the entity did something, after which it may be gone.
    /// - Throws: `EngineError` if the level can't go on.
    @discardableResult
    mutating func runThink(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) -> Bool {
        let time = self[number].nextThink
        guard time > 0, Double(time) <= Double(level.time) + 0.001 else { return true }
        self[number].nextThink = 0
        guard let action = self[number].think else { throw .drop("NULL ent->think") }
        try think(number, action, in: &engine)
        return false
    }

    /// Moves an entity through everything (`SV_Physics_Noclip`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func runThroughEverything(
        _ number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard try runThink(number, in: &engine) else { return }
        turn(number, in: &engine)
        engine.move(number, to: engine[number].state.origin + Self.frameTime * self[number].velocity)
    }

    // MARK: Parts of a move

    /// How long a frame lasts, as id passes it to functions that take a `float`.
    static let frameTime = Float(LevelState.frameTime)

    /// Turns an entity as far as it turns in a frame.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    func turn(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].state.angles += Self.frameTime * self[number].angularVelocity
    }

    /// Keeps an entity from getting faster than the server allows (`SV_CheckVelocity`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func limitVelocity(of number: EntityNumber, in engine: borrowing some GameEngine) {
        let limit = engine.value(of: "sv_maxvelocity")
        for axis in 0..<3 {
            if self[number].velocity[axis] > limit {
                self[number].velocity[axis] = limit
            } else if self[number].velocity[axis] < -limit {
                self[number].velocity[axis] = -limit
            }
        }
    }

    /// Pulls an entity down for one frame (`SV_AddGravity`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func addGravity(to number: EntityNumber, in engine: borrowing some GameEngine) {
        let pull = Double(self[number].gravity * engine.value(of: "sv_gravity")) * LevelState.frameTime
        self[number].velocity.z = Float(Double(self[number].velocity.z) - pull)
    }

    /// Returns a velocity that has lost what went into a surface (`ClipVelocity`).
    ///
    /// - Parameters:
    ///   - velocity: The velocity before.
    ///   - normal: The direction in which the surface faces.
    ///   - bounce: 1 to slide along the surface, more to bounce off.
    /// - Returns: The velocity after, without the parts that are nearly 0.
    static func clipped(_ velocity: SIMD3<Float>, by normal: SIMD3<Float>, bounce: Float) -> SIMD3<Float> {
        var result = velocity - normal * (velocity.dot(normal) * bounce)
        for axis in 0..<3 where Double(result[axis]) > -0.1 && Double(result[axis]) < 0.1 { result[axis] = 0 }
        return result
    }

    /// Lets two entities that ran into each other touch (`SV_Impact`).
    ///
    /// - Parameters:
    ///   - mover: The entity that moved.
    ///   - other: What it ran into.
    ///   - trace: How it ran into it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func collide(
        _ mover: EntityNumber, with other: EntityNumber, _ trace: TraceResult, in engine: inout some GameEngine
    ) throws(EngineError) {
        if engine[mover].solidity != .none {
            let contact = Contact(normal: trace.normal, surface: trace.surface)
            try touch(mover, by: other, contact: contact, in: &engine)
        }
        if engine[other].solidity != .none { try touch(other, by: mover, contact: nil, in: &engine) }
    }

    /// Returns whether an entity is stuck where it is (`SV_TestEntityPosition`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if something solid is in the same place.
    func isStuck(_ number: EntityNumber, in engine: inout some GameEngine) -> Bool {
        let origin = engine[number].state.origin
        let query = TraceQuery(
            from: origin, to: origin, box: engine[number].box, mask: moveMask(of: number, in: engine))
        return engine.trace(query, passing: number).trace.startsSolid
    }

    /// Returns what stops an entity when it moves.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: Its own mask, or solid things if it has none.
    func moveMask(of number: EntityNumber, in engine: borrowing some GameEngine) -> Contents {
        let mask = engine[number].clipMask
        return mask.isEmpty ? .solidMask : mask
    }
}
