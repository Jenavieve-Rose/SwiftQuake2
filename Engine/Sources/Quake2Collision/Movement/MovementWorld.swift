// SPDX-License-Identifier: GPL-2.0-or-later
// The two functions that pmove_t of id's game/q_shared.h brings along.
public import Quake2Foundation

/// What a player bumps into: the map, and the doors, lifts, monsters and players in it.
///
/// The server and the player's machine know different things about them, so each brings its own.
///
/// ```swift
/// struct EmptyMap: MovementWorld {
///     let map: CollisionMap
///     var workspace = TraceWorkspace()
///
///     mutating func trace(from start: SIMD3<Float>, to end: SIMD3<Float>, box: BoundingBox) -> MovementContact<Int> {
///         let query = TraceQuery(from: start, to: end, box: box, mask: .playerSolidMask)
///         let trace = map.trace(query, using: &workspace)
///         return MovementContact(trace: trace, entity: trace.fraction < 1 ? 0 : nil)
///     }
///
///     mutating func contents(at point: SIMD3<Float>) -> Contents { map.contents(at: point) }
/// }
/// ```
public protocol MovementWorld {
    /// What the world calls the things in it.
    associatedtype Entity: Sendable

    /// Sweeps the player's box through the world.
    ///
    /// - Parameters:
    ///   - start: Where the player is.
    ///   - end: Where the player is meant to go.
    ///   - box: The player's box.
    /// - Returns: How far the box got, and what stopped it.
    mutating func trace(from start: SIMD3<Float>, to end: SIMD3<Float>, box: BoundingBox) -> MovementContact<Entity>

    /// Returns what there is at a point.
    ///
    /// - Parameter point: The point.
    /// - Returns: The contents of the map and of everything in it that can hold water.
    mutating func contents(at point: SIMD3<Float>) -> Contents
}

/// How far the player's box got, and what stopped it (`trace_t` with its `ent`).
public struct MovementContact<Entity: Sendable>: Sendable {
    /// How far the box got.
    public var trace: TraceResult

    /// What was hit, or `nil` for nothing.
    public var entity: Entity?

    /// Creates a contact.
    ///
    /// - Parameters:
    ///   - trace: How far the box got.
    ///   - entity: What was hit, or `nil`.
    public init(trace: TraceResult, entity: Entity?) {
        self.trace = trace
        self.entity = entity
    }
}
