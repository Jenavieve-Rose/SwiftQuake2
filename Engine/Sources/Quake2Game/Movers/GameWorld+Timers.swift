// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of func_timer, func_conveyor and func_killbox in id's game/g_func.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Timers

    /// Makes a timer, which sets off its targets again and again (`SP_func_timer`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnTimer(_ number: EntityNumber, in engine: inout some GameEngine) {
        if self[number].wait == 0 { self[number].wait = 1 }
        self[number].use = .timer
        self[number].think = .timerFire
        if self[number].randomWait >= self[number].wait {
            self[number].randomWait = Float(Double(self[number].wait) - LevelState.frameTime)
            let place = engine[number].state.origin.consoleText
            engine.log("func_timer at \(place) has random >= wait\n")
        }
        if self[number].spawnFlags & 1 != 0 {
            let timer = self[number]
            let start = Double(level.time) + 1 + Double(spawnKeys.pauseTime) + Double(timer.delay)
            let variation = random.signedValue() * Double(timer.randomWait)
            self[number].nextThink = Float(start + Double(timer.wait) + variation)
            self[number].activator = engine.reference(to: number)
        }
        engine[number].flags = .hidden
    }

    /// Sets off a timer's targets, and plans the next time (`func_timer_think`).
    ///
    /// - Parameters:
    ///   - number: The timer.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireTimer(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try useTargets(of: number, activator: engine.entity(self[number].activator), in: &engine)
        let variation = random.signedValue() * Double(self[number].randomWait)
        self[number].nextThink = Float(Double(level.time + self[number].wait) + variation)
    }

    /// Turns a timer on or off (`func_timer_use`).
    ///
    /// - Parameters:
    ///   - number: The timer.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useTimer(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].activator = activator.map { engine.reference(to: $0) }
        if self[number].nextThink != 0 {
            self[number].nextThink = 0
        } else if self[number].delay != 0 {
            self[number].nextThink = level.time + self[number].delay
        } else {
            try fireTimer(number, in: &engine)
        }
    }

    // MARK: Conveyors

    /// Makes a conveyor belt (`SP_func_conveyor`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnConveyor(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if self[number].speed == 0 { self[number].speed = 100 }
        if self[number].spawnFlags & 1 == 0 {
            self[number].count = Int32(truncatingLikeX86: Double(self[number].speed))
            self[number].speed = 0
        }
        self[number].use = .conveyor
        try setModel(of: number, in: &engine)
        engine[number].solidity = .brushModel
        engine.link(number)
    }

    /// Turns a conveyor belt on or off (`func_conveyor_use`).
    ///
    /// - Parameter number: The belt.
    mutating func switchConveyor(_ number: EntityNumber) {
        if self[number].spawnFlags & 1 != 0 {
            self[number].speed = 0
            self[number].spawnFlags &= ~1
        } else {
            self[number].speed = Float(self[number].count)
            self[number].spawnFlags |= 1
        }
        if self[number].spawnFlags & 2 == 0 { self[number].count = 0 }
    }

    // MARK: Kill boxes

    /// Makes a place in which everything dies when it is set off (`SP_func_killbox`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnKillBox(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try setModel(of: number, in: &engine)
        self[number].use = .killBox
        engine[number].flags = .hidden
    }
}
