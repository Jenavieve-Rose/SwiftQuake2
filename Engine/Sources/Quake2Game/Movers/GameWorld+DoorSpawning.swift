// SPDX-License-Identifier: GPL-2.0-or-later
// SP_func_door, SP_func_door_rotating, SP_func_water, Think_CalcMoveSpeed and Think_SpawnDoorTrigger of id's
// game/g_func.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The meaning of a door's ``GameEntity/spawnFlags`` (`DOOR_`).
    enum DoorSpawnFlags {
        /// It begins at its other end (`DOOR_START_OPEN`).
        static let startsOpen: Int32 = 1

        /// It turns the other way (`DOOR_REVERSE`).
        static let isReversed: Int32 = 2

        /// It doesn't turn back when it is blocked (`DOOR_CRUSHER`).
        static let crushes: Int32 = 4

        /// Monsters can't open it (`DOOR_NOMONSTER`).
        static let ignoresMonsters: Int32 = 8

        /// It runs through all its pictures.
        static let animates: Int32 = 16

        /// It stays where it is until it is set off again (`DOOR_TOGGLE`).
        static let toggles: Int32 = 32

        /// It turns around the x axis, or, if it slides, runs through its pictures fast (`DOOR_X_AXIS`).
        static let turnsAroundX: Int32 = 64

        /// It turns around the y axis (`DOOR_Y_AXIS`).
        static let turnsAroundY: Int32 = 128
    }

    // MARK: Making doors

    /// Makes a door that slides (`SP_func_door`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnDoor(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        loadDoorSounds(of: number, in: &engine)
        try prepareSlide(of: number, in: &engine)
        self[number].blocked = .door
        self[number].use = .door
        setUsualSpeed(of: number, to: 100, times: engine.isDeathmatch ? 2 : 1)
        if self[number].wait == 0 { self[number].wait = 3 }
        if spawnKeys.lip == 0 { spawnKeys.lip = 8 }
        if self[number].damage == 0 { self[number].damage = 2 }
        setSlide(of: number, in: &engine)
        self[number].mover.phase = .bottom
        makeShootable(number, in: &engine)
        if self[number].health == 0 { giveMessage(to: number, in: &engine) }
        setMoverPath(of: number, in: engine)
        let flags = self[number].spawnFlags
        if flags & DoorSpawnFlags.animates != 0 { engine[number].state.effects.insert(.animatesAll) }
        if flags & DoorSpawnFlags.turnsAroundX != 0 { engine[number].state.effects.insert(.animatesAllFast) }
        finishDoor(number, in: &engine)
    }

    /// Makes a door that turns (`SP_func_door_rotating`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnTurningDoor(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        engine[number].state.angles = .zero
        let flags = self[number].spawnFlags
        self[number].moveDirection = Self.turnAxis(
            isX: flags & DoorSpawnFlags.turnsAroundX != 0, isY: flags & DoorSpawnFlags.turnsAroundY != 0,
            isReversed: flags & DoorSpawnFlags.isReversed != 0)
        if spawnKeys.distance == 0 {
            let place = engine[number].state.origin.consoleText
            engine.log("\(self[number].className ?? "") at \(place) with no distance set\n")
            spawnKeys.distance = 90
        }
        let distance = Float(spawnKeys.distance)
        self[number].firstPosition = .zero
        self[number].secondPosition = SIMD3<Float>.zero + distance * self[number].moveDirection
        self[number].mover.distance = distance
        self[number].movement = .push
        engine[number].solidity = .brushModel
        try setModel(of: number, in: &engine)
        self[number].blocked = .door
        self[number].use = .door
        setUsualSpeed(of: number, to: 100)
        if self[number].wait == 0 { self[number].wait = 3 }
        if self[number].damage == 0 { self[number].damage = 2 }
        loadDoorSounds(of: number, in: &engine)
        if flags & DoorSpawnFlags.startsOpen != 0 {
            engine[number].state.angles = self[number].secondPosition
            self[number].secondPosition = self[number].firstPosition
            self[number].firstPosition = engine[number].state.angles
            self[number].moveDirection *= -1
        }
        makeShootable(number, in: &engine)
        giveMessage(to: number, in: &engine)
        self[number].mover.phase = .bottom
        setMoverPath(of: number, in: engine)
        self[number].mover.startOrigin = engine[number].state.origin
        self[number].mover.startAngles = self[number].firstPosition
        self[number].mover.endOrigin = engine[number].state.origin
        self[number].mover.endAngles = self[number].secondPosition
        if flags & DoorSpawnFlags.animates != 0 { engine[number].state.effects.insert(.animatesAll) }
        finishDoor(number, in: &engine)
    }

    /// Makes water that rises and sinks like a door (`SP_func_water`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnWater(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try prepareSlide(of: number, in: &engine)
        if 1...2 ~= self[number].soundSet {
            self[number].mover.startSound = engine.soundIndex(named: "world/mov_watr.wav")
            self[number].mover.endSound = engine.soundIndex(named: "world/stp_watr.wav")
        }
        setSlide(of: number, in: &engine)
        self[number].mover.phase = .bottom
        if self[number].speed == 0 { self[number].speed = 25 }
        if self[number].wait == 0 { self[number].wait = -1 }
        setMoverPath(of: number, in: engine)
        self[number].mover.acceleration = self[number].speed
        self[number].mover.deceleration = self[number].speed
        self[number].use = .door
        if self[number].wait == -1 { self[number].spawnFlags |= DoorSpawnFlags.toggles }
        self[number].className = "func_door"
        engine.link(number)
    }

    // MARK: Parts of making a door

    /// Finds in which direction an entity slides, and gives it its brush model.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    private mutating func prepareSlide(
        of number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].moveDirection = engine[number].state.angles.moveDirection
        engine[number].state.angles = .zero
        self[number].movement = .push
        engine[number].solidity = .brushModel
        try setModel(of: number, in: &engine)
    }

    /// Finds the two places between which an entity slides.
    ///
    /// If it starts open, they are exchanged.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    private mutating func setSlide(of number: EntityNumber, in engine: inout some GameEngine) {
        let origin = engine[number].state.origin
        let distance = slideDistance(of: number, in: engine)
        let other = origin + distance * self[number].moveDirection
        self[number].mover.distance = distance
        let startsOpen = self[number].spawnFlags & DoorSpawnFlags.startsOpen != 0
        self[number].firstPosition = startsOpen ? other : origin
        self[number].secondPosition = startsOpen ? origin : other
        engine[number].state.origin = self[number].firstPosition
    }

    /// Loads the sounds of a door, unless it is silent.
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - engine: What the game can ask of the server.
    private mutating func loadDoorSounds(of number: EntityNumber, in engine: inout some GameEngine) {
        guard self[number].soundSet != 1 else { return }
        self[number].mover.startSound = engine.soundIndex(named: "doors/dr1_strt.wav")
        self[number].mover.middleSound = engine.soundIndex(named: "doors/dr1_mid.wav")
        self[number].mover.endSound = engine.soundIndex(named: "doors/dr1_end.wav")
    }

    /// Lets a door with health open when it is shot.
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - engine: What the game can ask of the server.
    private mutating func makeShootable(_ number: EntityNumber, in engine: inout some GameEngine) {
        guard self[number].health != 0 else { return }
        self[number].vulnerability = .hurt
        self[number].death = .door
        self[number].maximumHealth = self[number].health
    }

    /// Lets a door that something else opens show its text when a player touches it.
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - engine: What the game can ask of the server.
    mutating func giveMessage(to number: EntityNumber, in engine: inout some GameEngine) {
        guard self[number].keys.name != nil, self[number].keys.message != nil else { return }
        _ = engine.soundIndex(named: "misc/talk.wav")
        self[number].touch = .doorMessage
    }

    /// Places a door, and plans what it does in the next frame, when its whole team is there.
    ///
    /// - Parameters:
    ///   - number: The door.
    ///   - engine: What the game can ask of the server.
    private mutating func finishDoor(_ number: EntityNumber, in engine: inout some GameEngine) {
        // A door without a team is a team of one, which makes the rest simpler.
        if self[number].keys.team == nil { self[number].teamLeader = engine.reference(to: number) }
        engine.link(number)
        let isSetOff = self[number].health != 0 || self[number].keys.name != nil
        planNextFrame(isSetOff ? .doorMatchSpeeds : .doorSpawnTrigger, for: number)
    }

    // MARK: The first frame

    /// Lets all parts of a team arrive at the same time (`Think_CalcMoveSpeed`).
    ///
    /// - Parameters:
    ///   - number: The first part. Nothing happens for the others.
    ///   - engine: What the game can ask of the server.
    mutating func matchDoorSpeeds(of number: EntityNumber, in engine: borrowing some GameEngine) {
        guard !self[number].flags.contains(.followsTeam) else { return }
        var shortest = abs(self[number].mover.distance)
        var next = engine.entity(self[number].nextInTeam)
        while let part = next {
            let distance = abs(self[part].mover.distance)
            if distance < shortest { shortest = distance }
            next = engine.entity(self[part].nextInTeam)
        }
        let time = shortest / self[number].mover.speed
        next = number
        while let part = next {
            let mover = self[part].mover
            let speed = abs(mover.distance) / time
            let ratio = speed / mover.speed
            let isAtOnce = mover.acceleration == mover.speed
            self[part].mover.acceleration = isAtOnce ? speed : mover.acceleration * ratio
            let stopsAtOnce = mover.deceleration == mover.speed
            self[part].mover.deceleration = stopsAtOnce ? speed : mover.deceleration * ratio
            self[part].mover.speed = speed
            next = engine.entity(self[part].nextInTeam)
        }
    }

    /// Makes the trigger around a team of doors by which they open (`Think_SpawnDoorTrigger`).
    ///
    /// - Parameters:
    ///   - number: The first door of the team. Nothing happens for the others.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    mutating func spawnDoorTrigger(
        for number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard !self[number].flags.contains(.followsTeam) else { return }
        var box = engine[number].absoluteBox
        var next = engine.entity(self[number].nextInTeam)
        while let part = next {
            let other = engine[part].absoluteBox
            for axis in 0..<3 {
                box.minimum[axis] = min(box.minimum[axis], other.minimum[axis])
                box.maximum[axis] = max(box.maximum[axis], other.maximum[axis])
            }
            next = engine.entity(self[part].nextInTeam)
        }
        let trigger = try spawn(in: &engine)
        engine[trigger].box = BoundingBox(
            from: box.minimum - SIMD3(60, 60, 0), to: box.maximum + SIMD3(60, 60, 0))
        engine[trigger].owner = engine.reference(to: number)
        engine[trigger].solidity = .trigger
        self[trigger].movement = .none
        self[trigger].touch = .doorTrigger
        engine.link(trigger)
        if self[number].spawnFlags & DoorSpawnFlags.startsOpen != 0 {
            setAreaPortals(of: number, areOpen: true, in: &engine)
        }
        matchDoorSpeeds(of: number, in: engine)
    }
}
