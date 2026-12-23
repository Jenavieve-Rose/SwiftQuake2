// SPDX-License-Identifier: GPL-2.0-or-later
// Move_Calc, Move_Begin, Move_Final, Move_Done, Think_AccelMove and AngleMove_ of id's game/g_func.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: What movers have in common

    /// Gives an entity the brush model that its map says.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the map doesn't say one.
    func setModel(of number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard let model = self[number].keys.model else { throw .drop("PF_setmodel: NULL") }
        engine.setModel(model, of: number)
    }

    /// Plays the sound of a mover's beginning or end.
    ///
    /// Of a team, only the first part is heard.
    ///
    /// - Parameters:
    ///   - sound: The sound, or none.
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    func playMoverSound(_ sound: SoundIndex, of number: EntityNumber, in engine: inout some GameEngine) {
        guard sound != .none, !self[number].flags.contains(.followsTeam) else { return }
        engine.play(SoundRequest(sound, of: number, on: [.toEveryone, .voice], attenuation: 3))
    }

    /// Begins the sounds of a mover that starts.
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    func startMoverSounds(of number: EntityNumber, in engine: inout some GameEngine) {
        guard !self[number].flags.contains(.followsTeam) else { return }
        playMoverSound(self[number].mover.startSound, of: number, in: &engine)
        engine[number].state.sound = self[number].mover.middleSound
    }

    /// Ends the sounds of a mover that stops.
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    func stopMoverSounds(of number: EntityNumber, in engine: inout some GameEngine) {
        guard !self[number].flags.contains(.followsTeam) else { return }
        playMoverSound(self[number].mover.endSound, of: number, in: &engine)
        engine[number].state.sound = .none
    }

    /// Hurts what is in a mover's way.
    ///
    /// Players and monsters lose a little health. Anything else is destroyed.
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - other: What is in the way.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if a player or a monster is in the way, which this function doesn't hurt.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func clearWay(
        of number: EntityNumber, from other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        if isPlayer(other) || engine[other].flags.contains(.monster) { return true }
        let entity = engine.reference(to: other)
        try crush(other, with: number, damage: 100_000, in: &engine)
        // Gibs and the like go away by themselves. id's code let the empty place explode too, at the map's origin.
        if isPresent(entity, in: engine) { replaceWithExplosion(other, in: &engine) }
        return false
    }

    /// Hurts an entity as a mover does.
    ///
    /// - Parameters:
    ///   - other: The entity.
    ///   - number: The mover.
    ///   - damage: How much it hurts.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func crush(
        _ other: EntityNumber, with number: EntityNumber, damage: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        let origin = engine[other].state.origin
        try hurt(other, by: Hit(from: number, at: origin, damage: damage, knockback: 1, cause: .crush), in: &engine)
    }

    /// Returns whether an entity's team is being moved right now, so that a new move can begin at once.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if the move has to wait for the next frame.
    private func isMovingNow(_ number: EntityNumber, in engine: borrowing some GameEngine) -> Bool {
        let leader = self[number].flags.contains(.followsTeam) ? engine.entity(self[number].teamLeader) : number
        return engine.entity(level.currentEntity) == leader
    }

    /// Plans what an entity does in the next frame.
    ///
    /// - Parameters:
    ///   - action: What it does.
    ///   - number: The entity.
    mutating func planNextFrame(_ action: ThinkAction, for number: EntityNumber) {
        self[number].think = action
        self[number].nextThink = level.time(after: LevelState.frameTime)
    }

    // MARK: Straight moves

    /// Lets a mover go to a place (`Move_Calc`).
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - destination: The place.
    ///   - ending: What happens when it is there.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func startMove(
        of number: EntityNumber, to destination: SIMD3<Float>, then ending: MoveEnding,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].velocity = .zero
        self[number].mover.direction = destination - engine[number].state.origin
        self[number].mover.remainingDistance = self[number].mover.direction.normalize()
        self[number].mover.ending = ending
        let mover = self[number].mover
        if mover.speed != mover.acceleration || mover.speed != mover.deceleration {
            self[number].mover.currentSpeed = 0
            planNextFrame(.moveAccelerating, for: number)
        } else if isMovingNow(number, in: engine) {
            try beginMove(of: number, in: &engine)
        } else {
            planNextFrame(.moveBegin, for: number)
        }
    }

    /// Lets a mover go at full speed until the last frame of its way (`Move_Begin`).
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func beginMove(of number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let speed = self[number].mover.speed
        let distance = self[number].mover.remainingDistance
        if Double(speed) * LevelState.frameTime >= Double(distance) {
            try finishMove(of: number, in: &engine)
            return
        }
        self[number].velocity = speed * self[number].mover.direction
        let frames = Float((Double(distance / speed) / LevelState.frameTime).rounded(.down))
        let way = Double(frames * speed) * LevelState.frameTime
        self[number].mover.remainingDistance = Float(Double(distance) - way)
        self[number].nextThink = level.time(after: Double(frames) * LevelState.frameTime)
        self[number].think = .moveFinal
    }

    /// Lets a mover go the rest of its way in one frame (`Move_Final`).
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func finishMove(of number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let mover = self[number].mover
        if mover.remainingDistance == 0 {
            try endMove(of: number, in: &engine)
            return
        }
        self[number].velocity = Float(Double(mover.remainingDistance) / LevelState.frameTime) * mover.direction
        planNextFrame(.moveDone, for: number)
    }

    /// Stops a mover at its end (`Move_Done`).
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func endMove(of number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].velocity = .zero
        if let ending = self[number].mover.ending { try endMove(of: number, ending, in: &engine) }
    }

    /// Changes the speed of a mover that starts and stops smoothly (`Think_AccelMove`).
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func accelerateMove(of number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].mover.remainingDistance -= self[number].mover.currentSpeed
        if self[number].mover.currentSpeed == 0 { self[number].mover.planAcceleration() }
        self[number].mover.accelerate()
        let mover = self[number].mover
        if mover.remainingDistance <= mover.currentSpeed {
            try finishMove(of: number, in: &engine)
            return
        }
        self[number].velocity = (mover.currentSpeed * 10) * mover.direction
        planNextFrame(.moveAccelerating, for: number)
    }

    // MARK: Turns

    /// Lets a mover turn to its other position (`AngleMove_Calc`).
    ///
    /// - Parameters:
    ///   - number: The mover, whose phase says to which position.
    ///   - ending: What happens when it is there.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func startTurn(
        of number: EntityNumber, then ending: MoveEnding, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].angularVelocity = .zero
        self[number].mover.ending = ending
        if isMovingNow(number, in: engine) {
            try beginTurn(of: number, in: &engine)
        } else {
            planNextFrame(.turnBegin, for: number)
        }
    }

    /// Returns how far a mover still has to turn.
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The three angles.
    private func remainingTurn(of number: EntityNumber, in engine: borrowing some GameEngine) -> SIMD3<Float> {
        let mover = self[number].mover
        return (mover.phase == .rising ? mover.endAngles : mover.startAngles) - engine[number].state.angles
    }

    /// Lets a mover turn at full speed until the last frame (`AngleMove_Begin`).
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func beginTurn(of number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let turn = remainingTurn(of: number, in: engine)
        let time = turn.length / self[number].mover.speed
        if Double(time) < LevelState.frameTime {
            try finishTurn(of: number, in: &engine)
            return
        }
        let frames = Float((Double(time) / LevelState.frameTime).rounded(.down))
        self[number].angularVelocity = Float(1 / Double(time)) * turn
        self[number].nextThink = level.time(after: Double(frames) * LevelState.frameTime)
        self[number].think = .turnFinal
    }

    /// Lets a mover turn the rest in one frame (`AngleMove_Final`).
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func finishTurn(of number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let turn = remainingTurn(of: number, in: engine)
        if turn == .zero {
            try endTurn(of: number, in: &engine)
            return
        }
        self[number].angularVelocity = Float(1 / LevelState.frameTime) * turn
        planNextFrame(.turnDone, for: number)
    }

    /// Stops a mover that turned (`AngleMove_Done`).
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func endTurn(of number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].angularVelocity = .zero
        if let ending = self[number].mover.ending { try endMove(of: number, ending, in: &engine) }
    }
}
