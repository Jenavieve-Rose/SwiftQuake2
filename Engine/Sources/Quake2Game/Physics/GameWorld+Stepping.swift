// SPDX-License-Identifier: GPL-2.0-or-later
// SV_AddRotationalFriction and SV_Physics_Step of id's game/g_phys.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The speed below which friction doesn't get weaker (`sv_stopspeed`).
    private static let stopSpeed: Float = 100

    /// Moves something that stands on the ground and falls when the ground is gone (`SV_Physics_Step`).
    ///
    /// Monsters move so, and boxes that can be pushed.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func runStepping(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if engine.entity(self[number].ground) == nil { checkGround(of: number, in: &engine) }
        let wasOnGround = engine.entity(self[number].ground) != nil
        limitVelocity(of: number, in: engine)
        if self[number].angularVelocity != .zero { slowTurn(of: number, in: &engine) }
        let landsHard = !wasOnGround && fall(number, in: engine)
        slowRise(of: number)
        if self[number].velocity != .zero {
            if wasOnGround || !self[number].flags.isDisjoint(with: [.swims, .flies]) {
                applyFriction(to: number, in: &engine)
            }
            let isMonster = engine[number].flags.contains(.monster)
            try slide(number, stoppedBy: isMonster ? .monsterSolidMask : .solidMask, in: &engine)
            engine.link(number)
            try touchTriggers(with: number, in: &engine)
            guard engine[number].isInUse else { return }
            if landsHard, engine.entity(self[number].ground) != nil { engine.play("world/land.wav", of: number) }
        }
        try runThink(number, in: &engine)
    }

    /// Pulls down an entity that has no ground, unless it flies or swims.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it is falling so fast that its landing is heard.
    private mutating func fall(_ number: EntityNumber, in engine: borrowing some GameEngine) -> Bool {
        let flags = self[number].flags
        let depth = self[number].liquidDepth
        guard !flags.contains(.flies), !(flags.contains(.swims) && depth > 2) else { return false }
        let isFast = Double(self[number].velocity.z) < Double(engine.value(of: "sv_gravity")) * -0.1
        if depth == 0 { addGravity(to: number, in: engine) }
        return isFast
    }

    /// Slows down the turning of an entity (`SV_AddRotationalFriction`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    private mutating func slowTurn(of number: EntityNumber, in engine: inout some GameEngine) {
        turn(number, in: &engine)
        let step = Float(LevelState.frameTime * Double(Self.stopSpeed) * 6)
        for axis in 0..<3 {
            let speed = self[number].angularVelocity[axis]
            self[number].angularVelocity[axis] = speed > 0 ? max(speed - step, 0) : min(speed + step, 0)
        }
    }

    /// Slows down the rising and sinking of what flies or swims.
    ///
    /// - Parameter number: The entity.
    private mutating func slowRise(of number: EntityNumber) {
        let flags = self[number].flags
        if flags.contains(.flies), self[number].velocity.z != 0 {
            self[number].velocity.z *= Self.remainingShare(of: abs(self[number].velocity.z), friction: 2)
        }
        if flags.contains(.swims), self[number].velocity.z != 0 {
            let friction = Float(self[number].liquidDepth)
            self[number].velocity.z *= Self.remainingShare(of: abs(self[number].velocity.z), friction: friction)
        }
    }

    /// Slows down an entity on the ground.
    ///
    /// Dead monsters that lie over an edge slide on.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    private mutating func applyFriction(to number: EntityNumber, in engine: inout some GameEngine) {
        if self[number].health <= 0, !standsFirmly(number, in: &engine) { return }
        let velocity = self[number].velocity
        let speed = Float(Double(velocity.x * velocity.x + velocity.y * velocity.y).squareRoot())
        guard speed != 0 else { return }
        let share = Self.remainingShare(of: speed, friction: 6)
        self[number].velocity.x *= share
        self[number].velocity.y *= share
    }

    /// Returns how much of a speed is left after a frame of friction.
    ///
    /// - Parameters:
    ///   - speed: The speed, which isn't 0.
    ///   - friction: How strong the friction is.
    /// - Returns: The share, from 0 to 1.
    private static func remainingShare(of speed: Float, friction: Float) -> Float {
        let control = max(speed, stopSpeed)
        let rest = Float(Double(speed) - LevelState.frameTime * Double(control) * Double(friction))
        return max(rest, 0) / speed
    }
}
