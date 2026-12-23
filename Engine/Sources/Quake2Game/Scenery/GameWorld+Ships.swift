// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of misc_viper, misc_strogg_ship, misc_viper_bomb, misc_teleporter and misc_teleporter_dest in id's
// game/g_misc.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Ships

    /// Makes a ship that flies along a path once it is set off (`SP_misc_viper` and `SP_misc_strogg_ship`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - model: How it looks.
    ///   - engine: What the game can ask of the server.
    mutating func spawnShip(_ number: EntityNumber, _ model: String, in engine: inout some GameEngine) {
        guard self[number].keys.target != nil else {
            let place = engine[number].absoluteBox.minimum.consoleText
            engine.log("\(self[number].className ?? "") without a target at \(place)\n")
            free(number, in: &engine)
            return
        }
        if self[number].speed == 0 { self[number].speed = 300 }
        self[number].movement = .push
        engine[number].solidity = .none
        engine[number].state.model = engine.modelIndex(named: model)
        engine[number].box = BoundingBox(from: SIMD3(-16, -16, 0), to: SIMD3(16, 16, 32))
        planNextFrame(.trainFind, for: number)
        self[number].use = .ship
        engine[number].flags.insert(.hidden)
        self[number].mover.speed = self[number].speed
        self[number].mover.acceleration = self[number].speed
        self[number].mover.deceleration = self[number].speed
        engine.link(number)
    }

    /// Lets a ship appear and fly off (`misc_viper_use` and `misc_strogg_ship_use`).
    ///
    /// - Parameters:
    ///   - number: The ship.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useShip(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        engine[number].flags.remove(.hidden)
        self[number].use = .train
        try useTrain(number, activator: activator, in: &engine)
    }

    // MARK: The bomb

    /// Makes the bomb of a ship (`SP_misc_viper_bomb`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnBomb(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].movement = .none
        engine[number].solidity = .none
        engine[number].box = BoundingBox(from: SIMD3(repeating: -8), to: SIMD3(repeating: 8))
        engine[number].state.model = engine.modelIndex(named: "models/objects/bomb/tris.md2")
        if self[number].damage == 0 { self[number].damage = 1000 }
        self[number].use = .bomb
        engine[number].flags.insert(.hidden)
        engine.link(number)
    }

    /// Drops the bomb, as fast as the ship flies (`misc_viper_bomb_use`).
    ///
    /// - Parameters:
    ///   - number: The bomb.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    mutating func dropBomb(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) {
        engine[number].solidity = .box
        engine[number].flags.remove(.hidden)
        engine[number].state.effects.insert(.rocket)
        self[number].use = nil
        self[number].movement = .toss
        self[number].preThink = .bombTilt
        self[number].touch = .bombExplode
        self[number].activator = activator.map { engine.reference(to: $0) }
        self[number].timestamp = level.time
        // Without a ship, for which id's code didn't look, the bomb falls straight down.
        guard let ship = entity(ofClass: "misc_viper", after: nil, in: engine) else { return }
        self[number].velocity = self[ship].mover.speed * self[ship].mover.direction
        self[number].mover.direction = self[ship].mover.direction
    }

    /// Turns the falling bomb down (`misc_viper_bomb_prethink`).
    ///
    /// - Parameters:
    ///   - number: The bomb.
    ///   - engine: What the game can ask of the server.
    mutating func tiltBomb(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].ground = nil
        let time = max(self[number].timestamp - level.time, -1)
        var direction = (1 + time) * self[number].mover.direction
        direction.z = time
        let roll = engine[number].state.angles.z
        engine[number].state.angles = direction.directionAngles
        engine[number].state.angles.z = roll + 10
    }

    /// Lets the bomb explode where it falls (`misc_viper_bomb_touch`).
    ///
    /// - Parameters:
    ///   - number: The bomb.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func explodeBomb(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let entity = engine.reference(to: number)
        try useTargets(of: number, activator: engine.entity(self[number].activator), in: &engine)
        guard isPresent(entity, in: engine) else { return }
        engine[number].state.origin.z = engine[number].absoluteBox.minimum.z + 1
        try explodeByDamage(of: number, attacker: number, cause: .bomb, in: &engine)
        replaceWithExplosion(number, .explosion2, in: &engine)
    }

    // MARK: Teleporters

    /// The box of the disc on which players are teleported.
    private static let teleporterBox = BoundingBox(from: SIMD3(-32, -32, -24), to: SIMD3(32, 32, -16))

    /// Makes the disc to which a teleporter leads (`SP_misc_teleporter_dest`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnTeleporterExit(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine.setModel("models/objects/dmspot/tris.md2", of: number)
        engine[number].state.skin = 0
        engine[number].solidity = .box
        engine[number].box = Self.teleporterBox
        engine.link(number)
    }

    /// Makes a teleporter with the trigger on it (`SP_misc_teleporter`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    mutating func spawnTeleporter(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard let target = self[number].keys.target else {
            engine.log("teleporter without a target.\n")
            free(number, in: &engine)
            return
        }
        engine[number].state.effects = .teleporter
        engine[number].state.sound = engine.soundIndex(named: "world/amb10.wav")
        spawnTeleporterExit(number, in: &engine)
        engine[number].state.skin = 1
        let trigger = try spawn(in: &engine)
        self[trigger].touch = .teleporter
        engine[trigger].solidity = .trigger
        self[trigger].keys.target = target
        engine[trigger].owner = engine.reference(to: number)
        engine[trigger].state.origin = engine[number].state.origin
        engine[trigger].box = BoundingBox(from: SIMD3(-8, -8, 8), to: SIMD3(8, 8, 24))
        engine.link(trigger)
    }

    /// Teleports a player (`teleporter_touch`).
    ///
    /// - Parameters:
    ///   - other: Who touches it.
    ///   - number: The trigger on the teleporter.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func teleport(
        _ other: EntityNumber, from number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let commandAngles = self[player: other]?.visit.commandAngles else { return }
        guard let target = self[number].keys.target, let exit = entity(named: target, after: nil, in: engine) else {
            engine.log("Couldn't find destination\n")
            return
        }
        engine.unlink(other)
        let origin = engine[exit].state.origin
        engine[other].state.origin = origin + SIMD3(0, 0, 10)
        engine[other].state.oldOrigin = origin
        self[other].velocity = .zero
        if let disc = engine.entity(engine[number].owner) { engine[disc].state.event = .playerTeleport }
        engine[other].state.event = .playerTeleport
        let turn = engine[exit].state.angles - commandAngles
        if var state = engine[player: other]?.state {
            // The player is held for a moment, in steps of 8 ms.
            state.movement.timer = 160 >> 3
            state.movement.flags.insert(.teleported)
            for axis in 0..<3 {
                let steps = Int32(truncatingLikeX86: Double(turn[axis] * 65536 / 360))
                state.movement.angleOffsets[axis] = Int16(truncatingIfNeeded: steps)
            }
            state.viewAngles = .zero
            engine[player: other]?.state = state
        }
        engine[other].state.angles = .zero
        self[player: other]?.viewAngles = .zero
        try clearSpace(for: other, in: &engine)
        engine.link(other)
    }
}
