// SPDX-License-Identifier: GPL-2.0-or-later
// ai_move, ai_stand, ai_walk, ai_charge and ai_turn of id's game/g_ai.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets a monster step as a picture of its move says.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - gait: How it steps.
    ///   - distance: How far.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func step<Act>(
        _ number: EntityNumber, _ gait: MonsterStep<Act>.Gait, by distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch gait {
        case .none: break
        case .stand: try standWatch(number, distance, in: &engine)
        case .walk: try walkBeat(number, distance, in: &engine)
        case .run: try pursue(by: number, distance, in: &engine)
        case .charge: try charge(number, distance, in: &engine)
        case .move: try stepAhead(number, distance, in: &engine)
        case .turn:
            if distance != 0 { try stepAhead(number, distance, in: &engine) }
            guard engine[number].isInUse, try !findEnemy(for: number, in: &engine) else { return }
            turnToIdeal(number, in: &engine)
        }
    }

    /// Lets a monster step to where it looks (`ai_move`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - distance: How far.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func stepAhead(
        _ number: EntityNumber, _ distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        try walk(number, toward: engine[number].state.angles.y, by: distance, in: &engine)
    }

    /// Lets a monster stand and look for players (`ai_stand`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - distance: How far its picture moves it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func standWatch(
        _ number: EntityNumber, _ distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        if distance != 0 { try stepAhead(number, distance, in: &engine) }
        guard engine[number].isInUse, let kind = monster(number) else { return }
        if self[number].monster.flags.contains(.standsGround) {
            try holdGround(number, in: &engine)
            return
        }
        if try findEnemy(for: number, in: &engine) { return }
        if level.time > self[number].monster.pauseEnd {
            try kind.walk(number, world: &self, engine: &engine)
            return
        }
        guard self[number].spawnFlags & 1 == 0, kind.abilities.contains(.idles), isTimeForSound(of: number) else {
            return
        }
        try kind.idle(number, world: &self, engine: &engine)
        planNextSound(of: number)
    }

    /// Lets a monster that stays where it is turn to its enemy and attack.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func holdGround(
        _ number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = engine.entity(self[number].enemy) else {
            try findEnemy(for: number, in: &engine)
            return
        }
        self[number].idealYaw = (engine[enemy].state.origin - engine[number].state.origin).yaw
        if engine[number].state.angles.y != self[number].idealYaw,
            self[number].monster.flags.contains(.standsGroundForNow)
        {
            self[number].monster.flags.subtract([.standsGround, .standsGroundForNow])
            try monster(number)?.run(number, world: &self, engine: &engine)
        }
        turnToIdeal(number, in: &engine)
        try dealWithEnemy(of: number, in: &engine)
    }

    /// Lets a monster walk its beat and look for players (`ai_walk`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - distance: How far.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func walkBeat(
        _ number: EntityNumber, _ distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        try moveToGoal(number, by: distance, in: &engine)
        guard engine[number].isInUse, let kind = monster(number) else { return }
        if try findEnemy(for: number, in: &engine) { return }
        guard kind.abilities.contains(.searches), isTimeForSound(of: number) else { return }
        try kind.search(number, world: &self, engine: &engine)
        planNextSound(of: number)
    }

    /// Returns whether a monster with nothing to do should be heard now.
    ///
    /// The first time it only chooses when, so that the monsters of a map aren't heard at once.
    ///
    /// - Parameter number: The monster.
    /// - Returns: `true` if it is time.
    private mutating func isTimeForSound(of number: EntityNumber) -> Bool {
        let next = self[number].monster.nextIdleSound
        guard level.time > next else { return false }
        if next == 0 { self[number].monster.nextIdleSound = level.time + random.unitValue() * 15 }
        return next != 0
    }

    /// Chooses when a monster with nothing to do is heard again, 15 to 30 seconds from now.
    ///
    /// - Parameter number: The monster.
    private mutating func planNextSound(of number: EntityNumber) {
        self[number].monster.nextIdleSound = level.time + 15 + random.unitValue() * 15
    }

    /// Lets a monster turn to its enemy and step ahead (`ai_charge`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - distance: How far.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func charge(
        _ number: EntityNumber, _ distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        if let enemy = engine.entity(self[number].enemy) {
            self[number].idealYaw = (engine[enemy].state.origin - engine[number].state.origin).yaw
            turnToIdeal(number, in: &engine)
        }
        if distance != 0 { try stepAhead(number, distance, in: &engine) }
    }
}
