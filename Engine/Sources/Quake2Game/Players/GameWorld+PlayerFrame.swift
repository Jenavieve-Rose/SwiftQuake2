// SPDX-License-Identifier: GPL-2.0-or-later
// ClientEndServerFrame, SV_CalcRoll and G_SetClientEvent of id's game/p_view.c, and ClientEndServerFrames of g_main.c.
import Foundation
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// How a player walks in this frame, from which the view, the weapon and the footsteps sway.
///
/// ```swift
/// let stride = takeStride(of: player, in: engine)
/// if stride.speed > 225 { playFootstep() }
/// ```
struct PlayerStride {
    /// Where the player looks.
    var axes: AngleAxes

    /// How fast the player goes along the ground (`xyspeed`).
    var speed: Float

    /// How far the bobbing goes on in this frame (`bobmove`).
    var step: Float

    /// Which step it is; the right foot goes forward in the odd ones (`bobcycle`).
    var cycle: Int32

    /// How far the body is lifted, from 0 to 1 (`bobfracsin`).
    var lift: Float
}

extension GameWorld {
    /// Works out what every player sees, once everything else has moved (`ClientEndServerFrames`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func endPlayerFrames(in engine: inout some GameEngine) throws(EngineError) {
        guard runsPlayers else { return }
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse else { continue }
            try endFrame(of: player, in: &engine)
        }
    }

    /// Works out what a player sees and hears, and what the others see of the player (`ClientEndServerFrame`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func endFrame(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        // Something else may have moved the player since the last command. Without this the view would lag behind.
        let origin = engine[player].state.origin
        let velocity = self[player].velocity
        engine[player: player]?.state.movement.origin = Self.eighths(origin)
        engine[player: player]?.state.movement.velocity = Self.eighths(velocity)
        if level.intermissionStart != 0 {
            engine[player: player]?.state.blend.w = 0
            engine[player: player]?.state.fieldOfView = 90
            showStatistics(of: player, in: &engine)
            return
        }
        try sufferSurroundings(player, in: &engine)
        let stride = takeStride(of: player, in: &engine)
        try land(player, in: &engine)
        showHarm(to: player, axes: stride.axes, in: &engine)
        moveView(of: player, stride, in: &engine)
        moveGun(of: player, stride, in: &engine)
        colorView(of: player, in: &engine)
        if self[player: player]?.visit.isSpectator == true {
            showSpectatorStatistics(of: player, in: &engine)
        } else {
            showStatistics(of: player, in: &engine)
        }
        copyStatistics(ofChased: player, in: &engine)
        makeFootstep(of: player, stride, in: &engine)
        showEffects(on: player, in: &engine)
        playSounds(of: player, in: &engine)
        animate(player, isRunning: stride.speed != 0, in: &engine)
        let newOldVelocity = self[player].velocity
        self[player: player]?.oldVelocity = newOldVelocity
        self[player: player]?.view.oldAngles = engine[player: player]?.state.viewAngles ?? .zero
        self[player: player]?.view.kickOrigin = .zero
        self[player: player]?.view.kickAngles = .zero
        if self[player: player]?.panels.contains(.scores) == true, level.frameNumber & 31 == 0 {
            let killer = engine.entity(self[player].enemy)
            sendScoreboard(to: player, killer: killer, isReliable: false, in: &engine)
        }
    }

    /// Returns a place or a speed in eighths of a unit, as the player's machine gets it.
    ///
    /// - Parameter vector: The place or speed.
    /// - Returns: The whole numbers, which start again from below when they are too large.
    static func eighths(_ vector: SIMD3<Float>) -> SIMD3<Int16> {
        var result = SIMD3<Int16>.zero
        for axis in 0..<3 {
            result[axis] = Int16(truncatingIfNeeded: Int32(truncatingLikeX86: Double(vector[axis]) * 8))
        }
        return result
    }

    /// Turns a player's body to where the player looks, and moves the bobbing on.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: How the player walks.
    private mutating func takeStride(
        of player: EntityNumber, in engine: inout some GameEngine
    ) -> PlayerStride {
        let angles = self[player: player]?.viewAngles ?? .zero
        let axes = AngleAxes(angles: angles)
        let velocity = self[player].velocity
        let pitch = angles.x > 180 ? (-360 + angles.x) / 3 : angles.x / 3
        engine[player].state.angles = SIMD3(pitch, angles.y, roll(at: velocity, to: axes.right, in: engine) * 4)
        let speed = Float(Double(velocity.x * velocity.x + velocity.y * velocity.y).squareRoot())
        var view = self[player: player]?.view ?? PlayerViewState()
        if speed < 5 {
            view.bobStep = 0
            view.bobTime = 0
        } else if self[player].ground != nil {
            view.bobStep = speed > 210 ? 0.25 : speed > 100 ? 0.125 : 0.0625
        }
        view.bobTime += view.bobStep
        self[player: player]?.view = view
        let time = isDucking(player, in: engine) ? view.bobTime * 4 : view.bobTime
        return PlayerStride(
            axes: axes, speed: speed, step: view.bobStep, cycle: Int32(truncatingLikeX86: Double(time)),
            lift: Float(abs(sin(Double(time) * Double.pi))))
    }

    /// Returns how far a player leans to the side in a curve (`SV_CalcRoll`).
    ///
    /// - Parameters:
    ///   - velocity: The player's velocity.
    ///   - right: The direction to the player's right.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The angle in degrees.
    private func roll(
        at velocity: SIMD3<Float>, to right: SIMD3<Float>, in engine: borrowing some GameEngine
    ) -> Float {
        let speed = velocity.dot(right)
        let side = abs(speed)
        let most = engine.value(of: "sv_rollangle")
        let limit = engine.value(of: "sv_rollspeed")
        let angle = side < limit ? side * most / limit : most
        return speed < 0 ? -angle : angle
    }

    /// Lets a running player be heard at each step (`G_SetClientEvent`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - stride: How the player walks.
    ///   - engine: What the game can ask of the server.
    private func makeFootstep(of player: EntityNumber, _ stride: PlayerStride, in engine: inout some GameEngine) {
        guard engine[player].state.event == .none, self[player].ground != nil, stride.speed > 225 else { return }
        let next = (self[player: player]?.view.bobTime ?? 0) + stride.step
        if Int32(truncatingLikeX86: Double(next)) != stride.cycle { engine[player].state.event = .footstep }
    }
}
