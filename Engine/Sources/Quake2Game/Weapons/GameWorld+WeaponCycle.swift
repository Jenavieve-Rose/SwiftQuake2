// SPDX-License-Identifier: GPL-2.0-or-later
// Weapon_Generic of id's game/p_weapon.c.
import Quake2Foundation
public import Quake2Networking

extension GameWorld {
    /// Moves a weapon on by one picture, and fires it when it is time (`Weapon_Generic`).
    ///
    /// - Parameters:
    ///   - cycle: The weapon's pictures.
    ///   - weapon: The weapon.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func run(
        _ cycle: WeaponCycle, _ weapon: WeaponKind, of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        // The animations of the weapon would spoil those of a dead body.
        guard self[player].life == .alive, engine[player].state.model == Self.playerModel,
            let weaponry = self[player: player]?.weaponry, let frame = engine[player: player]?.state.gunFrame
        else { return }
        switch weaponry.phase {
        case .dropping:
            if frame == cycle.dropEnd { return try changeWeapon(of: player, in: &engine) }
            if Int(cycle.dropEnd) - Int(frame) == 4 { startPuttingAway(by: player, in: &engine) }
            engine[player: player]?.state.gunFrame = frame &+ 1
            return
        case .activating:
            if frame == cycle.activationEnd { self[player: player]?.weaponry.phase = .ready }
            engine[player: player]?.state.gunFrame = frame == cycle.activationEnd ? cycle.idleStart : frame &+ 1
            return
        case .ready, .firing: break
        }
        if weaponry.nextWeapon != nil, weaponry.phase != .firing {
            self[player: player]?.weaponry.phase = .dropping
            engine[player: player]?.state.gunFrame = cycle.dropStart
            if cycle.dropEnd - cycle.dropStart < 4 { startPuttingAway(by: player, in: &engine) }
            return
        }
        if weaponry.phase == .ready {
            guard takeTrigger(of: player) else {
                wait(cycle, by: player, in: &engine)
                return
            }
            pullTrigger(cycle, by: player, in: &engine)
        }
        if self[player: player]?.weaponry.phase == .firing {
            try goOnFiring(cycle, weapon, by: player, in: &engine)
        }
    }

    /// Returns whether a player pulls the trigger, and forgets that the key was pressed since the last frame.
    ///
    /// - Parameter player: The player.
    /// - Returns: `true` if so.
    mutating func takeTrigger(of player: EntityNumber) -> Bool {
        guard let record = self[player: player] else { return false }
        guard record.buttons.union(record.latchedButtons).contains(.attack) else { return false }
        self[player: player]?.latchedButtons.remove(.attack)
        return true
    }

    /// Shows the body of a player who puts the weapon away.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func startPuttingAway(by player: EntityNumber, in engine: inout some GameEngine) {
        let frames = PlayerFrames.weaponChange(isDucking: isDucking(player, in: engine))
        startAnimation(from: frames.upperBound + 1, to: frames.lowerBound, .reverse, of: player, in: &engine)
    }

    /// Shows the next picture of a weapon that waits, some of which stay for a while.
    ///
    /// - Parameters:
    ///   - cycle: The weapon's pictures.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func wait(_ cycle: WeaponCycle, by player: EntityNumber, in engine: inout some GameEngine) {
        guard let frame = engine[player: player]?.state.gunFrame else { return }
        if frame == cycle.idleEnd {
            engine[player: player]?.state.gunFrame = cycle.idleStart
            return
        }
        if cycle.pauses.contains(frame), random.next() & 15 != 0 { return }
        engine[player: player]?.state.gunFrame = frame &+ 1
    }

    /// Begins to fire, or clicks if there is no ammunition.
    ///
    /// - Parameters:
    ///   - cycle: The weapon's pictures.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func pullTrigger(
        _ cycle: WeaponCycle, by player: EntityNumber, in engine: inout some GameEngine
    ) {
        guard let record = self[player: player], let index = record.belongings.weapon else { return }
        if let ammunition = record.weaponry.ammunition, record.belongings[ammunition] < items[index].quantity {
            clickEmpty(by: player, in: &engine)
            return
        }
        engine[player: player]?.state.gunFrame = cycle.fireStart
        self[player: player]?.weaponry.phase = .firing
        startAttackAnimation(of: player, stepsBack: 1, in: &engine)
    }

    /// Shows the body of a player who shoots.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - stepsBack: How many frames before the first one it begins.
    ///   - engine: What the game can ask of the server.
    mutating func startAttackAnimation(
        of player: EntityNumber, stepsBack: Int32, in engine: inout some GameEngine
    ) {
        let frames = PlayerFrames.attack(isDucking: isDucking(player, in: engine))
        startAnimation(
            from: frames.lowerBound - stepsBack, to: frames.upperBound, .attack, of: player, in: &engine)
    }

    /// Fires if this picture is one for that, or else shows the next one.
    ///
    /// - Parameters:
    ///   - cycle: The weapon's pictures.
    ///   - weapon: The weapon.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func goOnFiring(
        _ cycle: WeaponCycle, _ weapon: WeaponKind, by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let frame = engine[player: player]?.state.gunFrame else { return }
        if cycle.shots.contains(frame) {
            if hasQuad(player) { engine.play("items/damage3.wav", of: player, on: .item) }
            try fire(weapon, by: player, in: &engine)
        } else {
            engine[player: player]?.state.gunFrame = frame &+ 1
        }
        if engine[player: player]?.state.gunFrame == cycle.idleStart + 1 {
            self[player: player]?.weaponry.phase = .ready
        }
    }

    /// Returns whether a player's hits are four times as hard at the moment.
    ///
    /// - Parameter player: The player.
    /// - Returns: `true` if so.
    public func hasQuad(_ player: EntityNumber) -> Bool {
        guard let end = self[player: player]?.quadEnd else { return false }
        return end > Float(level.frameNumber)
    }
}
