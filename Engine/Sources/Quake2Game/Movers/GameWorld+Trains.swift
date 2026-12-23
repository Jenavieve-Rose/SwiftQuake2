// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of func_train and trigger_elevator in id's game/g_func.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The meaning of a train's ``GameEntity/spawnFlags`` (`TRAIN_`).
    private enum TrainSpawnFlags {
        /// It moves (`TRAIN_START_ON`).
        static let isMoving: Int32 = 1

        /// It stops when it is set off again (`TRAIN_TOGGLE`).
        static let toggles: Int32 = 2

        /// It waits for what is in its way instead of crushing it (`TRAIN_BLOCK_STOPS`).
        static let waitsWhenBlocked: Int32 = 4
    }

    /// Makes a train, which goes from corner to corner of a path (`SP_func_train`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnTrain(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].movement = .push
        engine[number].state.angles = .zero
        self[number].blocked = .train
        if self[number].spawnFlags & TrainSpawnFlags.waitsWhenBlocked != 0 {
            self[number].damage = 0
        } else if self[number].damage == 0 {
            self[number].damage = 100
        }
        engine[number].solidity = .brushModel
        try setModel(of: number, in: &engine)
        if let noise = spawnKeys.noise { self[number].mover.middleSound = engine.soundIndex(named: noise) }
        if self[number].speed == 0 { self[number].speed = 100 }
        self[number].mover.speed = self[number].speed
        self[number].mover.acceleration = self[number].speed
        self[number].mover.deceleration = self[number].speed
        self[number].use = .train
        engine.link(number)
        if self[number].keys.target != nil {
            // The corners may not be there yet.
            planNextFrame(.trainFind, for: number)
        } else {
            let place = engine[number].absoluteBox.minimum.consoleText
            engine.log("func_train without a target at \(place)\n")
        }
    }

    /// Puts a train at the first corner of its path (`func_train_find`).
    ///
    /// - Parameters:
    ///   - number: The train.
    ///   - engine: What the game can ask of the server.
    mutating func placeTrain(_ number: EntityNumber, in engine: inout some GameEngine) {
        guard let target = self[number].keys.target else {
            engine.log("train_find: no target\n")
            return
        }
        guard let corner = pickTarget(named: target, in: &engine) else {
            engine.log("train_find: target \(target) not found\n")
            return
        }
        self[number].keys.target = self[corner].keys.target
        engine.move(number, to: engine[corner].state.origin - engine[number].box.minimum)
        if self[number].keys.name == nil { self[number].spawnFlags |= TrainSpawnFlags.isMoving }
        if self[number].spawnFlags & TrainSpawnFlags.isMoving != 0 {
            planNextFrame(.trainNext, for: number)
            self[number].activator = engine.reference(to: number)
        }
    }

    // MARK: Moving

    /// Sends a train to the next corner (`train_next`).
    ///
    /// - Parameters:
    ///   - number: The train.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func sendTrainOn(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        var hasJumped = false
        while let target = self[number].keys.target {
            guard let corner = pickTarget(named: target, in: &engine) else {
                engine.log("train_next: bad target \(target)\n")
                return
            }
            self[number].keys.target = self[corner].keys.target
            let origin = engine[corner].state.origin
            guard self[corner].spawnFlags & 1 != 0 else {
                self[number].mover.wait = self[corner].wait
                self[number].targetEntity = engine.reference(to: corner)
                startMoverSounds(of: number, in: &engine)
                try driveTrain(number, to: corner, in: &engine)
                return
            }
            // The train jumps to this corner, and goes on to the next.
            if hasJumped {
                let name = self[corner].className ?? ""
                engine.log("connected teleport path_corners, see \(name) at \(origin.consoleText)\n")
                return
            }
            hasJumped = true
            engine[number].state.origin = origin - engine[number].box.minimum
            engine[number].state.oldOrigin = engine[number].state.origin
            engine[number].state.event = .otherTeleport
            engine.link(number)
        }
    }

    /// Lets a train go to a corner (`train_resume`, and the end of `train_next`).
    ///
    /// - Parameters:
    ///   - number: The train.
    ///   - corner: The corner.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func driveTrain(
        _ number: EntityNumber, to corner: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let destination = engine[corner].state.origin - engine[number].box.minimum
        self[number].mover.phase = .top
        self[number].mover.startOrigin = engine[number].state.origin
        self[number].mover.endOrigin = destination
        try startMove(of: number, to: destination, then: .trainAtCorner, in: &engine)
        self[number].spawnFlags |= TrainSpawnFlags.isMoving
    }

    /// Lets a train wait at a corner, or go on, after setting off what the corner names (`train_wait`).
    ///
    /// - Parameters:
    ///   - number: The train.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func stopTrain(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if let corner = engine.entity(self[number].targetEntity), self[corner].keys.pathTarget != nil {
            let train = engine.reference(to: number)
            try usePathTarget(of: corner, activator: engine.entity(self[number].activator), in: &engine)
            guard isPresent(train, in: engine) else { return }
        }
        let wait = self[number].mover.wait
        guard wait != 0 else {
            try sendTrainOn(number, in: &engine)
            return
        }
        if wait > 0 {
            self[number].nextThink = level.time + wait
            self[number].think = .trainNext
        } else if self[number].spawnFlags & TrainSpawnFlags.toggles != 0 {
            try sendTrainOn(number, in: &engine)
            haltTrain(number)
        }
        stopMoverSounds(of: number, in: &engine)
    }

    /// Lets a train stand still until it is set off again.
    ///
    /// - Parameter number: The train.
    private mutating func haltTrain(_ number: EntityNumber) {
        self[number].spawnFlags &= ~TrainSpawnFlags.isMoving
        self[number].velocity = .zero
        self[number].nextThink = 0
    }

    /// Starts or stops a train (`train_use`).
    ///
    /// - Parameters:
    ///   - number: The train.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useTrain(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].activator = activator.map { engine.reference(to: $0) }
        if self[number].spawnFlags & TrainSpawnFlags.isMoving != 0 {
            if self[number].spawnFlags & TrainSpawnFlags.toggles != 0 { haltTrain(number) }
        } else if let corner = engine.entity(self[number].targetEntity) {
            try driveTrain(number, to: corner, in: &engine)
        } else {
            try sendTrainOn(number, in: &engine)
        }
    }

    /// Lets a train crush what is in its way (`train_blocked`).
    ///
    /// - Parameters:
    ///   - number: The train.
    ///   - other: What is in its way.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func blockTrain(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard try clearWay(of: number, from: other, in: &engine), level.time >= self[number].nextTouch,
            self[number].damage != 0
        else { return }
        self[number].nextTouch = level.time(after: 0.5)
        try crush(other, with: number, damage: self[number].damage, in: &engine)
    }

    // MARK: Elevators

    /// Finds the train that an elevator's buttons call (`trigger_elevator_init`).
    ///
    /// - Parameters:
    ///   - number: The elevator.
    ///   - engine: What the game can ask of the server.
    mutating func prepareElevator(_ number: EntityNumber, in engine: inout some GameEngine) {
        guard let target = self[number].keys.target else {
            engine.log("trigger_elevator has no target\n")
            return
        }
        guard let train = pickTarget(named: target, in: &engine) else {
            engine.log("trigger_elevator unable to find target \(target)\n")
            return
        }
        self[number].moveTarget = engine.reference(to: train)
        guard self[train].className == "func_train" else {
            engine.log("trigger_elevator target \(target) is not a train\n")
            return
        }
        self[number].use = .elevator
        engine[number].flags = .hidden
    }

    /// Sends an elevator to the floor whose button was pressed (`trigger_elevator_use`).
    ///
    /// - Parameters:
    ///   - number: The elevator.
    ///   - button: The button, whose path target is the floor's corner.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useElevator(
        _ number: EntityNumber, by button: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let train = engine.entity(self[number].moveTarget), self[train].nextThink == 0 else { return }
        guard let path = button.flatMap({ self[$0].keys.pathTarget }) else {
            engine.log("elevator used with no pathtarget\n")
            return
        }
        guard let corner = pickTarget(named: path, in: &engine) else {
            engine.log("elevator used with bad pathtarget: \(path)\n")
            return
        }
        self[train].targetEntity = engine.reference(to: corner)
        try driveTrain(train, to: corner, in: &engine)
    }
}
