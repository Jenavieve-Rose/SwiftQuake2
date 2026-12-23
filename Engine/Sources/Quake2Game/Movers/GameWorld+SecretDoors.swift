// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of func_door_secret in id's game/g_func.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The meaning of a secret door's ``GameEntity/spawnFlags`` (`SECRET_`).
    private enum SecretDoorSpawnFlags {
        /// It opens when it is shot, even if something else opens it too (`SECRET_ALWAYS_SHOOT`).
        static let isAlwaysShootable: Int32 = 1

        /// It first goes to the left (`SECRET_1ST_LEFT`).
        static let goesLeft: Int32 = 2

        /// It first goes down (`SECRET_1ST_DOWN`).
        static let goesDown: Int32 = 4
    }

    /// Makes a secret door, which goes back and then to the side (`SP_func_door_secret`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnSecretDoor(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].mover.startSound = engine.soundIndex(named: "doors/dr1_strt.wav")
        self[number].mover.middleSound = engine.soundIndex(named: "doors/dr1_mid.wav")
        self[number].mover.endSound = engine.soundIndex(named: "doors/dr1_end.wav")
        self[number].movement = .push
        engine[number].solidity = .brushModel
        try setModel(of: number, in: &engine)
        self[number].blocked = .secretDoor
        self[number].use = .secretDoor
        if isSecretDoorShootable(number) {
            self[number].health = 0
            self[number].vulnerability = .hurt
            self[number].death = .secretDoor
        }
        if self[number].damage == 0 { self[number].damage = 2 }
        if self[number].wait == 0 { self[number].wait = 5 }
        self[number].mover.acceleration = 50
        self[number].mover.deceleration = 50
        self[number].mover.speed = 50
        setSecretDoorPath(of: number, in: &engine)
        if self[number].health != 0 {
            self[number].vulnerability = .hurt
            self[number].death = .door
            self[number].maximumHealth = self[number].health
        } else {
            giveMessage(to: number, in: &engine)
        }
        self[number].className = "func_door"
        engine.link(number)
    }

    /// Finds the two places to which a secret door goes.
    ///
    /// - Parameters:
    ///   - number: The door, whose angles say where it goes and are then set to 0.
    ///   - engine: What the game can ask of the server.
    private mutating func setSecretDoorPath(of number: EntityNumber, in engine: inout some GameEngine) {
        let flags = self[number].spawnFlags
        let axes = AngleAxes(angles: engine[number].state.angles)
        engine[number].state.angles = .zero
        let size = engine[number].size
        let origin = engine[number].state.origin
        let length = abs(axes.forward.dot(size))
        let first: SIMD3<Float>
        if flags & SecretDoorSpawnFlags.goesDown != 0 {
            first = origin + (-1 * abs(axes.up.dot(size))) * axes.up
        } else {
            let side: Float = flags & SecretDoorSpawnFlags.goesLeft != 0 ? -1 : 1
            first = origin + (side * abs(axes.right.dot(size))) * axes.right
        }
        self[number].firstPosition = first
        self[number].secondPosition = first + length * axes.forward
    }

    /// Returns whether a secret door opens when it is shot.
    ///
    /// - Parameter number: The door.
    /// - Returns: `true` if nothing else opens it, or if the map says so.
    private func isSecretDoorShootable(_ number: EntityNumber) -> Bool {
        self[number].keys.name == nil || self[number].spawnFlags & SecretDoorSpawnFlags.isAlwaysShootable != 0
    }

    // MARK: Moving

    /// Opens a secret door that is closed (`door_secret_use`).
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func openSecretDoor(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard engine[number].state.origin == .zero else { return }
        try startMove(of: number, to: self[number].firstPosition, then: .secretDoorAside, in: &engine)
        setAreaPortals(of: number, areOpen: true, in: &engine)
    }

    /// Goes on when a secret door has come to the end of a part of its way (`door_secret_move1`, `3` and `5`, and
    /// `door_secret_done`).
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - ending: Which part has ended.
    ///   - engine: What the game can ask of the server.
    mutating func continueSecretDoor(
        _ number: EntityNumber, after ending: MoveEnding, in engine: inout some GameEngine
    ) {
        switch ending {
        case .secretDoorAside:
            self[number].nextThink = level.time + 1
            self[number].think = .secretDoorSlide
        case .secretDoorOpen:
            guard self[number].wait != -1 else { return }
            self[number].nextThink = level.time + self[number].wait
            self[number].think = .secretDoorReturn
        case .secretDoorHalfway:
            self[number].nextThink = level.time + 1
            self[number].think = .secretDoorClose
        default:
            if isSecretDoorShootable(number) {
                self[number].health = 0
                self[number].vulnerability = .hurt
            }
            setAreaPortals(of: number, areOpen: false, in: &engine)
        }
    }

    /// Lets a secret door crush what is in its way (`door_secret_blocked`).
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - other: What is in its way.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func blockSecretDoor(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard try clearWay(of: number, from: other, in: &engine), level.time >= self[number].nextTouch else {
            return
        }
        self[number].nextTouch = level.time(after: 0.5)
        try crush(other, with: number, damage: self[number].damage, in: &engine)
    }
}
