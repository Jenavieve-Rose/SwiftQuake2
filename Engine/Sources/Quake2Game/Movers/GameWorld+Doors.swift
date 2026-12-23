// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of func_door and func_door_rotating in id's game/g_func.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Opens or closes the area portals that a door targets (`door_use_areaportals`).
    ///
    /// Through a closed one nothing is seen or heard.
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - areOpen: Whether they open.
    ///   - engine: What the game can ask of the server.
    func setAreaPortals(of number: EntityNumber, areOpen: Bool, in engine: inout some GameEngine) {
        guard let target = self[number].keys.target else { return }
        var portal: EntityNumber?
        while let found = entity(named: target, after: portal, in: engine) {
            portal = found
            if isClass(found, "func_areaportal") {
                engine.setAreaPortal(Int(self[found].style), isOpen: areOpen)
            }
        }
    }

    // MARK: Moving

    /// Opens a door (`door_go_up`).
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - activator: Whoever opens it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func openDoor(
        _ number: EntityNumber, by activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch self[number].mover.phase {
        case .rising: return
        case .top:
            if self[number].mover.wait >= 0 { self[number].nextThink = level.time + self[number].mover.wait }
            return
        case .bottom, .falling: break
        }
        startMoverSounds(of: number, in: &engine)
        self[number].mover.phase = .rising
        try moveDoor(number, to: self[number].mover.endOrigin, then: .doorAtTop, in: &engine)
        try useTargets(of: number, activator: activator, in: &engine)
        setAreaPortals(of: number, areOpen: true, in: &engine)
    }

    /// Closes a door (`door_go_down`).
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func closeDoor(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        startMoverSounds(of: number, in: &engine)
        if self[number].maximumHealth != 0 {
            self[number].vulnerability = .hurt
            self[number].health = self[number].maximumHealth
        }
        self[number].mover.phase = .falling
        try moveDoor(number, to: self[number].mover.startOrigin, then: .doorAtBottom, in: &engine)
    }

    /// Lets a door slide or turn to its other end.
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - origin: Where it slides, if it doesn't turn.
    ///   - ending: What happens when it is there.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func moveDoor(
        _ number: EntityNumber, to origin: SIMD3<Float>, then ending: MoveEnding, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch self[number].className {
        case "func_door": try startMove(of: number, to: origin, then: ending, in: &engine)
        case "func_door_rotating": try startTurn(of: number, then: ending, in: &engine)
        default: break
        }
    }

    /// Lets a door wait at its end (`door_hit_top` and `door_hit_bottom`).
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - phase: Where it is.
    ///   - engine: What the game can ask of the server.
    mutating func stopDoor(
        _ number: EntityNumber, at phase: MoverState.Phase, in engine: inout some GameEngine
    ) {
        stopMoverSounds(of: number, in: &engine)
        self[number].mover.phase = phase
        guard phase == .top else {
            setAreaPortals(of: number, areOpen: false, in: &engine)
            return
        }
        guard self[number].spawnFlags & DoorSpawnFlags.toggles == 0, self[number].mover.wait >= 0 else { return }
        self[number].think = .doorGoDown
        self[number].nextThink = level.time + self[number].mover.wait
    }

    // MARK: What sets a door off

    /// Opens a team of doors, or closes it if that is how it works (`door_use`).
    ///
    /// - Parameters:
    ///   - number: The first door of the team. Nothing happens for the others.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useDoor(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard !self[number].flags.contains(.followsTeam) else { return }
        let phase = self[number].mover.phase
        let closes = self[number].spawnFlags & DoorSpawnFlags.toggles != 0 && (phase == .rising || phase == .top)
        var next: EntityNumber? = number
        while let door = next {
            self[door].keys.message = nil
            self[door].touch = nil
            if closes {
                try closeDoor(door, in: &engine)
            } else {
                try openDoor(door, by: activator, in: &engine)
            }
            next = engine.entity(self[door].nextInTeam)
        }
    }

    /// Opens a door for who comes near (`Touch_DoorTrigger`).
    ///
    /// - Parameters:
    ///   - trigger: The trigger around the door.
    ///   - other: Who comes near.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchDoorTrigger(
        _ trigger: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let isMonster = engine[other].flags.contains(.monster)
        guard self[other].health > 0, isMonster || isPlayer(other),
            let door = engine.entity(engine[trigger].owner)
        else { return }
        if isMonster, self[door].spawnFlags & DoorSpawnFlags.ignoresMonsters != 0 { return }
        guard level.time >= self[trigger].nextTouch else { return }
        self[trigger].nextTouch = level.time + 1
        try useDoor(door, activator: other, in: &engine)
    }

    /// Shows a player why a door doesn't open (`door_touch`).
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - other: What touches it.
    ///   - engine: What the game can ask of the server.
    mutating func touchDoor(_ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine) {
        guard isPlayer(other), level.time >= self[number].nextTouch else { return }
        self[number].nextTouch = level.time + 5
        engine.showInCenter(self[number].keys.message ?? "", to: other)
        engine.play("misc/talk1.wav", of: other)
    }

    /// Lets a team of doors turn back from what is in its way (`door_blocked`).
    ///
    /// - Parameters:
    ///   - number: The door that is blocked.
    ///   - other: What is in its way.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func blockDoor(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard try clearWay(of: number, from: other, in: &engine) else { return }
        try crush(other, with: number, damage: self[number].damage, in: &engine)
        // A door that never comes back would stay half open, so it goes on.
        guard self[number].spawnFlags & DoorSpawnFlags.crushes == 0, self[number].mover.wait >= 0 else { return }
        let opens = self[number].mover.phase == .falling
        var next = engine.entity(self[number].teamLeader)
        while let door = next {
            if opens {
                try openDoor(door, by: engine.entity(self[door].activator), in: &engine)
            } else {
                try closeDoor(door, in: &engine)
            }
            next = engine.entity(self[door].nextInTeam)
        }
    }

    /// Opens a team of doors of which one was shot (`door_killed`).
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - attacker: Whoever shot it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func shootDoor(
        _ number: EntityNumber, by attacker: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let leader = engine.entity(self[number].teamLeader) else { return }
        var next: EntityNumber? = leader
        while let door = next {
            self[door].health = self[door].maximumHealth
            self[door].vulnerability = .none
            next = engine.entity(self[door].nextInTeam)
        }
        try useDoor(leader, activator: attacker, in: &engine)
    }
}
