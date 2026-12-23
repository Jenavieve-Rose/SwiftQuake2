// SPDX-License-Identifier: GPL-2.0-or-later
// What pmove_t's two functions do on the server: PM_trace of id's game/p_client.c, and SV_PointContents.
public import Quake2Collision
public import Quake2Foundation
public import Quake2Game
public import Quake2Networking

extension ServerWorld: MovementWorld {
    /// Moves a player through the world (`Pmove`).
    ///
    /// - Parameters:
    ///   - move: Who moves, from where and by which command.
    ///   - hasAirAcceleration: `true` if players can steer in the air.
    /// - Returns: Where the player is now, and what was touched.
    public mutating func run(_ move: PlayerMove, hasAirAcceleration: Bool) -> MovementResult<EntityNumber> {
        mover = move
        defer { mover = nil }
        return PlayerMovement.run(
            move.command, from: move.state, wasMoved: move.wasMoved, hasAirAcceleration: hasAirAcceleration, in: &self)
    }

    /// Sweeps the moving player's box through the world.
    ///
    /// - Parameters:
    ///   - start: Where the player is.
    ///   - end: Where the player is meant to go.
    ///   - box: The player's box.
    /// - Returns: How far the box got, and what it hit: the map if nothing was hit.
    public mutating func trace(
        from start: SIMD3<Float>, to end: SIMD3<Float>, box: BoundingBox
    ) -> MovementContact<EntityNumber> {
        let query = TraceQuery(from: start, to: end, box: box, mask: mover?.mask ?? .playerSolidMask)
        return trace(query, passing: mover?.player)
    }
}
