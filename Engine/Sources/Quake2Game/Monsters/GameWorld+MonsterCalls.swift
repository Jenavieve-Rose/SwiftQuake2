// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/g_monster.c and g_ai.c that run when a target calls a monster.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Targets that call it

    /// Lets a monster go for the player who has set it off (`monster_use`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - activator: Who set it off, or `nil`.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func callMonster(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard engine.entity(self[number].enemy) == nil, self[number].health > 0, let activator,
            !self[activator].flags.contains(.noTarget),
            isPlayer(activator) || self[activator].monster.flags.contains(.isFriend)
        else { return }
        self[number].enemy = engine.reference(to: activator)
        try startFight(of: number, in: &engine)
    }

    /// Lets a hidden monster appear in the next frame (`monster_triggered_spawn_use`).
    ///
    /// It waits for a frame, so that it doesn't kill the one who has set it off.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - activator: Who set it off, or `nil`.
    ///   - engine: What the game can ask of the server.
    mutating func callHiddenMonster(
        _ number: EntityNumber, activator: EntityNumber?, in engine: borrowing some GameEngine
    ) {
        planNextFrame(.monsterAppear, for: number)
        if let activator, isPlayer(activator) { self[number].enemy = engine.reference(to: activator) }
        self[number].use = .monster
    }

    /// Lets a hidden monster appear, and kill what is in its place (`monster_triggered_spawn`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func showHiddenMonster(
        _ number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        engine[number].state.origin.z += 1
        try clearSpace(for: number, in: &engine)
        engine[number].solidity = .box
        self[number].movement = .step
        engine[number].flags.remove(.hidden)
        self[number].airEnd = level.time + 12
        engine.link(number)
        try beginDuty(of: number, in: &engine)
        if let enemy = engine.entity(self[number].enemy), self[number].spawnFlags & 1 == 0,
            !self[enemy].flags.contains(.noTarget)
        {
            try startFight(of: number, in: &engine)
        } else {
            self[number].enemy = nil
        }
    }
}
