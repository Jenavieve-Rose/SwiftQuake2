// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of func_plat in id's game/g_func.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The platform goes up only for players who stand at its bottom (`PLAT_LOW_TRIGGER`).
    private static let hasLowTrigger: Int32 = 1

    // MARK: Making a platform

    /// Makes a platform, which goes up when a player steps on it (`SP_func_plat`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model, or the game is full.
    mutating func spawnPlatform(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        engine[number].state.angles = .zero
        engine[number].solidity = .brushModel
        self[number].movement = .push
        try setModel(of: number, in: &engine)
        self[number].blocked = .platform
        func tenth(of value: Float, or usual: Float) -> Float { value == 0 ? usual : Float(Double(value) * 0.1) }
        self[number].speed = tenth(of: self[number].speed, or: 20)
        self[number].acceleration = tenth(of: self[number].acceleration, or: 5)
        self[number].deceleration = tenth(of: self[number].deceleration, or: 5)
        if self[number].damage == 0 { self[number].damage = 2 }
        if spawnKeys.lip == 0 { spawnKeys.lip = 8 }
        let origin = engine[number].state.origin
        let box = engine[number].box
        let ownHeight = (box.maximum.z - box.minimum.z) - Float(spawnKeys.lip)
        self[number].firstPosition = origin
        self[number].secondPosition = origin
        self[number].secondPosition.z -= spawnKeys.height != 0 ? Float(spawnKeys.height) : ownHeight
        self[number].use = .platform
        try spawnPlatformTrigger(for: number, in: &engine)
        if self[number].keys.name != nil {
            // It waits at the top until it is set off.
            self[number].mover.phase = .rising
        } else {
            engine.move(number, to: self[number].secondPosition)
            self[number].mover.phase = .bottom
        }
        setMoverPath(of: number, in: engine)
        self[number].mover.startSound = engine.soundIndex(named: "plats/pt1_strt.wav")
        self[number].mover.middleSound = engine.soundIndex(named: "plats/pt1_mid.wav")
        self[number].mover.endSound = engine.soundIndex(named: "plats/pt1_end.wav")
    }

    /// Copies an entity's speeds and its two positions to its mover's state.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func setMoverPath(of number: EntityNumber, in engine: borrowing some GameEngine) {
        let entity = self[number]
        self[number].mover.speed = entity.speed
        self[number].mover.acceleration = entity.acceleration
        self[number].mover.deceleration = entity.deceleration
        self[number].mover.wait = entity.wait
        self[number].mover.startOrigin = entity.firstPosition
        self[number].mover.startAngles = engine[number].state.angles
        self[number].mover.endOrigin = entity.secondPosition
        self[number].mover.endAngles = engine[number].state.angles
    }

    /// Makes the trigger in the middle of a platform by which it notices players (`plat_spawn_inside_trigger`).
    ///
    /// - Parameters:
    ///   - number: The platform.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    private mutating func spawnPlatformTrigger(
        for number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let trigger = try spawn(in: &engine)
        self[trigger].touch = .platformTrigger
        self[trigger].movement = .none
        engine[trigger].solidity = .trigger
        self[trigger].enemy = engine.reference(to: number)
        let box = engine[number].box
        var low = box.minimum + SIMD3(25, 25, 0)
        var high = box.maximum + SIMD3(-25, -25, 8)
        let way = self[number].firstPosition.z - self[number].secondPosition.z
        low.z = high.z - (way + Float(spawnKeys.lip))
        if self[number].spawnFlags & Self.hasLowTrigger != 0 { high.z = low.z + 8 }
        for axis in 0..<2 where high[axis] - low[axis] <= 0 {
            low[axis] = (box.minimum[axis] + box.maximum[axis]) * 0.5
            high[axis] = low[axis] + 1
        }
        engine[trigger].box = BoundingBox(from: low, to: high)
        engine.link(trigger)
    }

    // MARK: Moving

    /// Sends a platform down (`plat_go_down`).
    ///
    /// - Parameters:
    ///   - number: The platform.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func lowerPlatform(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        startMoverSounds(of: number, in: &engine)
        self[number].mover.phase = .falling
        try startMove(of: number, to: self[number].mover.endOrigin, then: .platformAtBottom, in: &engine)
    }

    /// Sends a platform up (`plat_go_up`).
    ///
    /// - Parameters:
    ///   - number: The platform.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func raisePlatform(
        _ number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        startMoverSounds(of: number, in: &engine)
        self[number].mover.phase = .rising
        try startMove(of: number, to: self[number].mover.startOrigin, then: .platformAtTop, in: &engine)
    }

    /// Lets a platform wait at its top or bottom (`plat_hit_top` and `plat_hit_bottom`).
    ///
    /// - Parameters:
    ///   - number: The platform.
    ///   - phase: Where it is.
    ///   - engine: What the game can ask of the server.
    mutating func stopPlatform(
        _ number: EntityNumber, at phase: MoverState.Phase, in engine: inout some GameEngine
    ) {
        stopMoverSounds(of: number, in: &engine)
        self[number].mover.phase = phase
        guard phase == .top else { return }
        self[number].think = .platformGoDown
        self[number].nextThink = level.time + 3
    }

    /// Lets a platform turn back from what is in its way (`plat_blocked`).
    ///
    /// - Parameters:
    ///   - number: The platform.
    ///   - other: What is in its way.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func blockPlatform(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard try clearWay(of: number, from: other, in: &engine) else { return }
        try crush(other, with: number, damage: self[number].damage, in: &engine)
        switch self[number].mover.phase {
        case .rising: try lowerPlatform(number, in: &engine)
        case .falling: try raisePlatform(number, in: &engine)
        case .top, .bottom: break
        }
    }

    /// Sends a platform down that waits to be set off (`Use_Plat`).
    ///
    /// - Parameters:
    ///   - number: The platform.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func usePlatform(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if self[number].think == nil { try lowerPlatform(number, in: &engine) }
    }

    /// Sends a platform up when a player steps on it, or keeps it up (`Touch_Plat_Center`).
    ///
    /// - Parameters:
    ///   - trigger: The platform's trigger.
    ///   - other: What is on the platform.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchPlatform(
        _ trigger: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard isPlayer(other), self[other].health > 0, let number = engine.entity(self[trigger].enemy) else { return }
        switch self[number].mover.phase {
        case .bottom: try raisePlatform(number, in: &engine)
        case .top: self[number].nextThink = level.time + 1
        case .rising, .falling: break
        }
    }
}
