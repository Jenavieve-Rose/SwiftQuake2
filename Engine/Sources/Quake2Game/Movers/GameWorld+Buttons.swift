// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of func_button and func_rotating in id's game/g_func.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Returns how far an entity can go in its direction until only a lip of it is seen.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The distance.
    func slideDistance(of number: EntityNumber, in engine: borrowing some GameEngine) -> Float {
        let direction = self[number].moveDirection
        let sizes = SIMD3(abs(direction.x), abs(direction.y), abs(direction.z))
        return sizes.dot(engine[number].size) - Float(spawnKeys.lip)
    }

    /// Gives an entity the usual speeds if its map doesn't say others.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - usual: The usual speed.
    ///   - factor: How many times as fast it is by the rules of the game.
    mutating func setUsualSpeed(of number: EntityNumber, to usual: Float, times factor: Float = 1) {
        if self[number].speed == 0 { self[number].speed = usual }
        self[number].speed *= factor
        if self[number].acceleration == 0 { self[number].acceleration = self[number].speed }
        if self[number].deceleration == 0 { self[number].deceleration = self[number].speed }
    }

    // MARK: Buttons

    /// Makes a button (`SP_func_button`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnButton(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].moveDirection = engine[number].state.angles.moveDirection
        engine[number].state.angles = .zero
        self[number].movement = .stop
        engine[number].solidity = .brushModel
        try setModel(of: number, in: &engine)
        if self[number].soundSet != 1 {
            self[number].mover.startSound = engine.soundIndex(named: "switches/butn2.wav")
        }
        setUsualSpeed(of: number, to: 40)
        if self[number].wait == 0 { self[number].wait = 3 }
        if spawnKeys.lip == 0 { spawnKeys.lip = 4 }
        let origin = engine[number].state.origin
        self[number].firstPosition = origin
        self[number].secondPosition = origin + slideDistance(of: number, in: engine) * self[number].moveDirection
        self[number].use = .button
        engine[number].state.effects.insert(.animatesFirstTwo)
        if self[number].health != 0 {
            self[number].maximumHealth = self[number].health
            self[number].death = .button
            self[number].vulnerability = .hurt
        } else if self[number].keys.name == nil {
            self[number].touch = .button
        }
        self[number].mover.phase = .bottom
        setMoverPath(of: number, in: engine)
        engine.link(number)
    }

    /// Presses a button (`button_fire`).
    ///
    /// - Parameters:
    ///   - number: The button.
    ///   - activator: Whoever presses it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func pressButton(
        _ number: EntityNumber, by activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].activator = activator.map { engine.reference(to: $0) }
        guard self[number].mover.phase != .rising, self[number].mover.phase != .top else { return }
        self[number].mover.phase = .rising
        playMoverSound(self[number].mover.startSound, of: number, in: &engine)
        try startMove(of: number, to: self[number].mover.endOrigin, then: .buttonPressed, in: &engine)
    }

    /// Sets off the targets of a button that is pressed all the way (`button_wait`).
    ///
    /// - Parameters:
    ///   - number: The button.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireButton(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].mover.phase = .top
        engine[number].state.effects.remove(.animatesFirstTwo)
        engine[number].state.effects.insert(.animatesNextTwo)
        try useTargets(of: number, activator: engine.entity(self[number].activator), in: &engine)
        engine[number].state.frame = 1
        if self[number].mover.wait >= 0 {
            self[number].nextThink = level.time + self[number].mover.wait
            self[number].think = .buttonReturn
        }
    }

    /// Lets a button come out again (`button_return`).
    ///
    /// - Parameters:
    ///   - number: The button.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func returnButton(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].mover.phase = .falling
        try startMove(of: number, to: self[number].mover.startOrigin, then: .buttonReleased, in: &engine)
        engine[number].state.frame = 0
        if self[number].health != 0 { self[number].vulnerability = .hurt }
    }

    /// Makes a button ready to be pressed again (`button_done`).
    ///
    /// - Parameters:
    ///   - number: The button.
    ///   - engine: What the game can ask of the server.
    mutating func releaseButton(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].mover.phase = .bottom
        engine[number].state.effects.remove(.animatesNextTwo)
        engine[number].state.effects.insert(.animatesFirstTwo)
    }

    /// Presses a button that was shot (`button_killed`).
    ///
    /// - Parameters:
    ///   - number: The button.
    ///   - attacker: Whoever shot it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func shootButton(
        _ number: EntityNumber, by attacker: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].health = self[number].maximumHealth
        self[number].vulnerability = .none
        try pressButton(number, by: attacker, in: &engine)
    }

    // MARK: What turns all the time

    /// Makes an entity that turns around an axis (`SP_func_rotating`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnRotating(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let flags = self[number].spawnFlags
        engine[number].solidity = .brushModel
        self[number].movement = flags & 32 != 0 ? .stop : .push
        self[number].moveDirection = Self.turnAxis(isX: flags & 4 != 0, isY: flags & 8 != 0, isReversed: flags & 2 != 0)
        if self[number].speed == 0 { self[number].speed = 100 }
        if self[number].damage == 0 { self[number].damage = 2 }
        self[number].use = .rotating
        self[number].blocked = .rotating
        if flags & 1 != 0 { switchRotating(number, in: &engine) }
        if flags & 64 != 0 { engine[number].state.effects.insert(.animatesAll) }
        if flags & 128 != 0 { engine[number].state.effects.insert(.animatesAllFast) }
        try setModel(of: number, in: &engine)
        engine.link(number)
    }

    /// Returns which of the three angles changes when something turns.
    ///
    /// - Parameters:
    ///   - isX: Whether it turns around the x axis.
    ///   - isY: Whether it turns around the y axis, if not around x.
    ///   - isReversed: Whether it turns the other way.
    /// - Returns: 1 or -1 for that angle. It is around the z axis if neither is set.
    static func turnAxis(isX: Bool, isY: Bool, isReversed: Bool) -> SIMD3<Float> {
        let axis: SIMD3<Float> = isX ? [0, 0, 1] : isY ? [1, 0, 0] : [0, 1, 0]
        return isReversed ? axis * -1 : axis
    }

    /// Lets something begin or stop to turn (`rotating_use`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func switchRotating(_ number: EntityNumber, in engine: inout some GameEngine) {
        if self[number].angularVelocity != .zero {
            engine[number].state.sound = .none
            self[number].angularVelocity = .zero
            self[number].touch = nil
        } else {
            engine[number].state.sound = self[number].mover.middleSound
            self[number].angularVelocity = self[number].speed * self[number].moveDirection
            if self[number].spawnFlags & 16 != 0 { self[number].touch = .rotatingHurt }
        }
    }
}
