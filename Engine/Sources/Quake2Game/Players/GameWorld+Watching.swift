// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/g_chase.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets someone who watches follow the first player who plays (`GetChaseTarget`).
    ///
    /// - Parameters:
    ///   - watcher: The player who watches.
    ///   - engine: What the game can ask of the server.
    mutating func chaseFirstPlayer(by watcher: EntityNumber, in engine: inout some GameEngine) {
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), isPlaying(player, in: engine) else { continue }
            self[player: watcher]?.chaseTarget = engine.reference(to: player)
            self[player: watcher]?.needsChaseUpdate = true
            followTarget(of: watcher, in: &engine)
            return
        }
        engine.showInCenter("No other players to chase.", to: watcher)
    }

    /// Returns whether a player is in the level and plays.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` for a free place and for those who only watch.
    private func isPlaying(_ player: EntityNumber, in engine: borrowing some GameEngine) -> Bool {
        engine[player].isInUse && self[player: player]?.visit.isSpectator == false
    }

    /// Lets someone who watches follow another player (`ChaseNext` and `ChasePrev`).
    ///
    /// - Parameters:
    ///   - watcher: The player who watches, and follows someone.
    ///   - step: 1 for the next player, -1 for the one before.
    ///   - engine: What the game can ask of the server.
    mutating func chaseNext(by watcher: EntityNumber, step: Int, in engine: borrowing some GameEngine) {
        guard let target = self[player: watcher]?.chaseTarget, let old = engine.entity(target) else { return }
        let count = session.maximumPlayers
        self[player: watcher]?.needsChaseUpdate = true
        for distance in 1..<max(count, 1) {
            let index = (old.index - 1 + step * distance + count * count) % count + 1
            guard let player = EntityNumber(index), isPlaying(player, in: engine) else { continue }
            self[player: watcher]?.chaseTarget = engine.reference(to: player)
            return
        }
    }

    /// Moves the eyes of someone who watches to a place behind the player who is followed (`UpdateChaseCam`).
    ///
    /// - Parameters:
    ///   - watcher: The player who watches.
    ///   - engine: What the game can ask of the server.
    mutating func followTarget(of watcher: EntityNumber, in engine: inout some GameEngine) {
        guard var target = engine.entity(self[player: watcher]?.chaseTarget) else { return }
        if !isPlaying(target, in: engine) {
            chaseNext(by: watcher, step: 1, in: engine)
            guard let next = engine.entity(self[player: watcher]?.chaseTarget), next != target else {
                self[player: watcher]?.chaseTarget = nil
                engine[player: watcher]?.state.movement.flags.remove(.notPredicted)
                return
            }
            target = next
        }
        guard let record = self[player: target], var state = engine[player: watcher]?.state else { return }
        engine[watcher].state.origin = placeBehind(target, looking: record.viewAngles, in: &engine)
        let isDead = self[target].life != .alive
        state.movement.kind = isDead ? .dead : .frozen
        let commandAngles = self[player: watcher]?.visit.commandAngles ?? .zero
        state.movement.angleOffsets = Self.shortAngles(record.viewAngles - commandAngles)
        state.movement.flags.insert(.notPredicted)
        if isDead {
            state.viewAngles = SIMD3(-15, record.killerYaw, 40)
        } else {
            state.viewAngles = record.viewAngles
            self[player: watcher]?.viewAngles = record.viewAngles
        }
        engine[player: watcher]?.state = state
        self[watcher].viewHeight = 0
        engine.link(watcher)
    }

    /// Returns a place behind and above a player, but not in a wall.
    ///
    /// - Parameters:
    ///   - target: The player.
    ///   - angles: Where the player looks.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The place.
    private func placeBehind(
        _ target: EntityNumber, looking angles: SIMD3<Float>, in engine: inout some GameEngine
    ) -> SIMD3<Float> {
        let origin = engine[target].state.origin
        let eyes = origin + SIMD3(0, 0, Float(self[target].viewHeight))
        var forward = AngleAxes(angles: SIMD3(min(angles.x, 56), angles.y, angles.z)).forward
        forward.normalize()
        var place = eyes + -30 * forward
        place.z = max(place.z, origin.z + 20)
        if self[target].ground == nil { place.z += 16 }
        place = Self.trace(from: eyes, to: place, passing: target, .solidMask, in: &engine).trace.end
        place += 2 * forward
        // Some room is left to the ceiling and to the floor.
        for room: Float in [6, -6] {
            let end = place + SIMD3(0, 0, room)
            let trace = Self.trace(from: place, to: end, passing: target, .solidMask, in: &engine).trace
            if trace.fraction < 1 { place = trace.end - SIMD3(0, 0, room) }
        }
        return place
    }
}
