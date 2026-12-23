// SPDX-License-Identifier: GPL-2.0-or-later
// InitTrigger, multi_trigger, and the functions of trigger_multiple, trigger_once, trigger_counter, trigger_always and
// trigger_key in id's game/g_trigger.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Makes an entity a place that notices what is in it (`InitTrigger`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func prepareTrigger(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        takeDirection(of: number, in: &engine)
        engine[number].solidity = .trigger
        self[number].movement = .none
        try setModel(of: number, in: &engine)
        engine[number].flags = .hidden
    }

    /// Turns the angles of an entity into its direction, if the map says them.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    private mutating func takeDirection(of number: EntityNumber, in engine: inout some GameEngine) {
        guard engine[number].state.angles != .zero else { return }
        self[number].moveDirection = engine[number].state.angles.moveDirection
        engine[number].state.angles = .zero
    }

    // MARK: Places that set off targets

    /// Makes a place that sets off its targets when someone enters it (`SP_trigger_multiple`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnTrigger(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        switch self[number].soundSet {
        case 1: self[number].noise = engine.soundIndex(named: "misc/secret.wav")
        case 2: self[number].noise = engine.soundIndex(named: "misc/talk.wav")
        case 3: self[number].noise = engine.soundIndex(named: "misc/trigger1.wav")
        default: break
        }
        if self[number].wait == 0 { self[number].wait = 0.2 }
        self[number].touch = .trigger
        self[number].movement = .none
        engine[number].flags.insert(.hidden)
        let isOff = self[number].spawnFlags & 4 != 0
        engine[number].solidity = isOff ? .none : .trigger
        self[number].use = isOff ? .triggerEnable : .trigger
        takeDirection(of: number, in: &engine)
        try setModel(of: number, in: &engine)
        engine.link(number)
    }

    /// Makes a place that sets off its targets once (`SP_trigger_once`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnSingleTrigger(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if self[number].spawnFlags & 1 != 0 {
            // Old maps use another bit for a trigger that is off at first.
            let middle = engine[number].box.minimum + 0.5 * engine[number].size
            self[number].spawnFlags = self[number].spawnFlags & ~1 | 4
            engine.log("fixed TRIGGERED flag on \(self[number].className ?? "") at \(middle.consoleText)\n")
        }
        self[number].wait = -1
        try spawnTrigger(number, in: &engine)
    }

    /// Makes a trigger work that was off (`trigger_enable`).
    ///
    /// - Parameters:
    ///   - number: The trigger.
    ///   - engine: What the game can ask of the server.
    mutating func enableTrigger(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].solidity = .trigger
        self[number].use = .trigger
        engine.link(number)
    }

    /// Sets off a trigger's targets, and lets it wait or go away (`multi_trigger`).
    ///
    /// - Parameters:
    ///   - number: The trigger.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireTrigger(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].activator = activator.map { engine.reference(to: $0) }
        guard self[number].nextThink == 0 else { return }
        try useTargets(of: number, activator: activator, in: &engine)
        if self[number].wait > 0 {
            self[number].think = .triggerReady
            self[number].nextThink = level.time + self[number].wait
        } else {
            // It can't go away now, because the list of what is touched may still be in use.
            self[number].touch = nil
            planNextFrame(.free, for: number)
        }
    }

    /// Sets off a trigger for who enters it (`Touch_Multi`).
    ///
    /// - Parameters:
    ///   - number: The trigger.
    ///   - other: Who enters it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchTrigger(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let flags = self[number].spawnFlags
        if isPlayer(other) {
            if flags & 2 != 0 { return }
        } else {
            guard engine[other].flags.contains(.monster), flags & 1 != 0 else { return }
        }
        let direction = self[number].moveDirection
        if direction != .zero, AngleAxes(angles: engine[other].state.angles).forward.dot(direction) < 0 { return }
        try fireTrigger(number, activator: other, in: &engine)
    }

    // MARK: Triggers without a place

    /// Makes a trigger that sets off its targets as soon as they are there (`SP_trigger_always`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    mutating func spawnImmediateTrigger(
        _ number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        if Double(self[number].delay) < 0.2 { self[number].delay = 0.2 }
        try useTargets(of: number, activator: number, in: &engine)
    }

    /// Makes a trigger that has to be set off several times (`SP_trigger_counter`).
    ///
    /// - Parameter number: The entity.
    mutating func spawnCounter(_ number: EntityNumber) {
        self[number].wait = -1
        if self[number].count == 0 { self[number].count = 2 }
        self[number].use = .counter
    }

    /// Counts how often a counter was set off, and sets off its targets the last time (`trigger_counter_use`).
    ///
    /// - Parameters:
    ///   - number: The counter.
    ///   - activator: Whoever sets it off, who is told how much is left.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useCounter(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard self[number].count != 0 else { return }
        self[number].count -= 1
        let count = self[number].count
        if self[number].spawnFlags & 1 == 0, let activator {
            engine.showInCenter(count != 0 ? "\(count) more to go..." : "Sequence completed!", to: activator)
            engine.play("misc/talk1.wav", of: activator)
        }
        if count == 0 { try fireTrigger(number, activator: activator, in: &engine) }
    }

    // MARK: Key triggers

    /// Makes a trigger that needs a key (`SP_trigger_key`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnKeyTrigger(_ number: EntityNumber, in engine: inout some GameEngine) {
        let place = engine[number].state.origin.consoleText
        guard let name = spawnKeys.item else {
            engine.log("no key item for trigger_key at \(place)\n")
            return
        }
        self[number].item = items.index(ofClass: name)
        guard self[number].item != nil else {
            engine.log("item \(name) not found for trigger_key at \(place)\n")
            return
        }
        guard self[number].keys.target != nil else {
            engine.log("\(self[number].className ?? "") at \(place) has no target\n")
            return
        }
        _ = engine.soundIndex(named: "misc/keytry.wav")
        _ = engine.soundIndex(named: "misc/keyuse.wav")
        self[number].use = .key
    }

    /// Sets off a key trigger's targets if the player has the key, which is used up (`trigger_key_use`).
    ///
    /// - Parameters:
    ///   - number: The trigger.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useKeyTrigger(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let key = self[number].item, let activator, let belongings = self[player: activator]?.belongings else {
            return
        }
        guard belongings[key] != 0 else {
            guard level.time >= self[number].nextTouch else { return }
            self[number].nextTouch = level.time + 5
            engine.showInCenter("You need the \(items[key].name)", to: activator)
            engine.play("misc/keytry.wav", of: activator)
            return
        }
        engine.play("misc/keyuse.wav", of: activator)
        if engine.isCooperative {
            takeKeyFromAll(key, usedBy: belongings, in: engine)
        } else {
            self[player: activator]?.belongings[key] -= 1
        }
        try useTargets(of: number, activator: activator, in: &engine)
        self[number].use = nil
    }

    /// Takes a key from all players of a co-operative game, because each has one of it.
    ///
    /// - Parameters:
    ///   - key: The key.
    ///   - belongings: What the player who uses it carries. Of the power cubes, one that this player has is taken.
    ///   - engine: What the game can ask of the server.
    private mutating func takeKeyFromAll(
        _ key: ItemIndex, usedBy belongings: Belongings, in engine: borrowing some GameEngine
    ) {
        let isPowerCube = items[key].className == "key_power_cube"
        let cube = (0..<8).map { Int32(1) << $0 }.first { belongings.powerCubes & $0 != 0 }
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse else { continue }
            if !isPowerCube {
                self[player: player]?.belongings[key] = 0
            } else if let cube, let own = self[player: player]?.belongings.powerCubes, own & cube != 0 {
                self[player: player]?.belongings[key] -= 1
                self[player: player]?.belongings.powerCubes &= ~cube
            }
        }
    }
}
