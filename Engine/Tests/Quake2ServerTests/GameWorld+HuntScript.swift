// SPDX-License-Identifier: GPL-2.0-or-later
// What the reference's game_script.c does among monsters.
import Foundation
import Quake2Foundation
import Quake2Networking

@testable import Quake2Game
@testable import Quake2Server

extension GameServer where Game == OwnTextGame {
    /// Changes the game's state between two frames.
    ///
    /// - Parameter change: Called once with the state and the engine.
    /// - Throws: What `change` throws.
    func change(_ change: (inout GameWorld, inout ServerEngine) throws -> Void) throws {
        guard var game = game.take() else { return }
        defer { self.game = game }
        try change(&game.base.world, &engine)
    }
}

extension GameWorld {
    /// Gives an entity full health that has lost some (`heal`).
    ///
    /// - Parameter number: The entity.
    mutating func heal(_ number: EntityNumber) {
        if (1..<100).contains(self[number].health) { self[number].health = 100 }
    }

    /// Takes most of an entity's health (`weaken`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - share: How much of it is left, in hundredths.
    mutating func weaken(_ number: EntityNumber, to share: Int32) {
        if self[number].health > 0 { self[number].health = max(1, self[number].health * share / 100) }
    }

    /// Hurts an entity as another (`strike`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - attacker: Who does it.
    ///   - damage: How hard the hit is.
    ///   - engine: The engine.
    /// - Throws: An error if the game fails.
    mutating func strike(
        _ number: EntityNumber, by attacker: EntityNumber, damage: Int32, in engine: inout ServerEngine
    ) throws {
        guard engine[number].isInUse, engine[attacker].isInUse, self[number].vulnerability != .none else { return }
        let place = engine[number].state.origin
        let hit = Hit(
            from: attacker, at: place, along: place - engine[attacker].state.origin, damage: damage,
            knockback: damage, cause: .shotgun)
        try hurt(number, by: hit, in: &engine)
    }

    /// Uses an entity as a player (`set_off`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - player: The player.
    ///   - engine: The engine.
    /// - Throws: An error if the game fails.
    mutating func setOff(_ number: EntityNumber, by player: EntityNumber, in engine: inout ServerEngine) throws {
        guard engine[number].isInUse else { return }
        try use(number, by: player, activator: player, in: &engine)
    }

    /// Leaves the level for another (`leave`).
    ///
    /// - Parameters:
    ///   - map: What the next map's name contains, with a `$` behind it.
    ///   - player: Who leaves.
    ///   - engine: The engine.
    /// - Throws: An error if the game fails.
    mutating func leave(for map: String, as player: EntityNumber, in engine: inout ServerEngine) throws {
        var exit = entity(ofClass: "target_changelevel", in: engine)
        while let number = exit {
            if self[number].keys.map?.contains(map) == true, self[number].use != nil {
                return try use(number, by: player, activator: player, in: &engine)
            }
            exit = entity(ofClass: "target_changelevel", after: number, in: engine)
        }
    }
}
