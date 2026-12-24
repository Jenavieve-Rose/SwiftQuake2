// SPDX-License-Identifier: GPL-2.0-or-later
// monster_start, monster_start_go and the functions that begin walking, flying and swimming monsters of id's
// game/g_monster.c.
public import Quake2Foundation
public import Quake2Networking

/// How a monster gets about, which decides how it begins.
///
/// ```swift
/// world[number].think = .monsterStart(.flies)
/// ```
public enum MonsterMotion: Sendable, Hashable, Codable {
    /// It walks on the ground (`walkmonster_start`).
    case walks

    /// It flies (`flymonster_start`).
    case flies

    /// It swims (`swimmonster_start`).
    case swims
}

/// The body with which a monster begins (what id's `SP_monster_` functions set).
///
/// ```swift
/// let body = MonsterBody(
///     model: engine.modelIndex(named: "models/monsters/berserk/tris.md2"),
///     box: BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32)), health: 240, gibHealth: -60, mass: 250)
/// ```
public struct MonsterBody: Sendable {
    /// Its model.
    public var model: ModelIndex

    /// Its second model, such as a weapon.
    public var model2 = ModelIndex.none

    /// The space that it takes.
    public var box: BoundingBox

    /// How much health it has.
    public var health: Int32

    /// With how little health it is torn to pieces.
    public var gibHealth: Int32

    /// How heavy it is.
    public var mass: Int32

    /// How it gets about.
    public var motion = MonsterMotion.walks

    /// Creates a body.
    ///
    /// - Parameters:
    ///   - model: Its model.
    ///   - model2: Its second model, such as a weapon.
    ///   - box: The space that it takes.
    ///   - health: How much health it has.
    ///   - gibHealth: With how little health it is torn to pieces.
    ///   - mass: How heavy it is.
    ///   - motion: How it gets about.
    public init(
        model: ModelIndex, model2: ModelIndex = .none, box: BoundingBox, health: Int32, gibHealth: Int32, mass: Int32,
        motion: MonsterMotion = .walks
    ) {
        self.model = model
        self.model2 = model2
        self.box = box
        self.health = health
        self.gibHealth = gibHealth
        self.mass = mass
        self.motion = motion
    }
}

extension Monster {
    /// Makes an entity a monster, which begins in the next frame (the end of id's `SP_monster_` functions).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: Which monster it becomes.
    ///   - body: Its body.
    ///   - move: The move with which it begins.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    public static func begin(
        _ number: EntityNumber, as kind: MonsterKind, _ body: MonsterBody, with move: Move,
        world: inout GameWorld, engine: inout some GameEngine
    ) {
        engine[number].state.model = body.model
        engine[number].state.model2 = body.model2
        engine[number].box = body.box
        engine[number].solidity = .box
        world[number].movement = .step
        world[number].health = body.health
        world[number].gibHealth = body.gibHealth
        world[number].mass = body.mass
        world[number].pain = .monster
        world[number].death = .monster
        world[number].monster.kind = kind
        world[number].monster.scale = scale
        begin(move, by: number, world: &world)
        engine.link(number)
        switch body.motion {
        case .walks: break
        case .flies: world[number].flags.insert(.flies)
        case .swims: world[number].flags.insert(.swims)
        }
        world[number].think = .monsterStart(body.motion)
        world.enlist(number, in: &engine)
        // Monsters of the same kind don't move in step.
        let frames = pictures(of: move).frames
        engine[number].state.frame = frames.lowerBound + UInt16(Int(world.random.next()) % frames.count)
    }
}

extension GameWorld {
    /// How long a monster rests that has nowhere to go.
    static let endlessPause: Float = 100_000_000

    /// Counts a monster and makes it one for the rules of the game (`monster_start`).
    ///
    /// - Parameters:
    ///   - number: The monster, which has its body.
    ///   - engine: What the game can ask of the server.
    fileprivate mutating func enlist(_ number: EntityNumber, in engine: inout some GameEngine) {
        let isFriend = self[number].monster.flags.contains(.isFriend)
        if self[number].spawnFlags & 4 != 0, !isFriend {
            self[number].spawnFlags &= ~4
            self[number].spawnFlags |= 1
        }
        if !isFriend { level.monsterCount += 1 }
        self[number].nextThink = level.time(after: LevelState.frameTime)
        engine[number].flags.insert(.monster)
        engine[number].state.renderFlags.insert(.interpolatesOrigin)
        self[number].vulnerability = .aimedAt
        self[number].airEnd = level.time + 12
        self[number].use = .monster
        self[number].maximumHealth = self[number].health
        engine[number].clipMask = .monsterSolidMask
        self[number].monster.livingBox = engine[number].box
        engine[number].state.skin = 0
        self[number].life = .alive
        engine[number].flags.remove(.deadMonster)
        engine[number].state.oldOrigin = engine[number].state.origin
        giveMapItem(to: number, in: &engine)
    }

    /// Gives a monster what it drops when it dies, if the map says so.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    mutating func giveMapItem(to number: EntityNumber, in engine: inout some GameEngine) {
        guard let name = spawnKeys.item else { return }
        self[number].item = items.indices.first { items[$0].className?.isEqualIgnoringASCIICase(to: name) == true }
        if self[number].item == nil {
            let place = engine[number].state.origin.consoleText
            engine.log("\(self[number].className ?? "") at \(place) has bad item: \(name)\n")
        }
    }

    // MARK: Its first frame

    /// Lets a monster begin what its map wants of it (`walkmonster_start_go` and its likes).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - motion: How it gets about.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func startMonster(
        _ number: EntityNumber, _ motion: MonsterMotion, in engine: inout some GameEngine
    ) throws(EngineError) {
        let appearsLater = self[number].spawnFlags & 2 != 0
        switch motion {
        case .walks:
            if !appearsLater, level.time < 1 {
                settleOnFloor(number, in: &engine)
                if engine.entity(self[number].ground) != nil { try checkPlace(of: number, in: &engine) }
            }
        case .flies: try checkPlace(of: number, in: &engine)
        case .swims: break
        }
        guard engine[number].isInUse else { return }
        if self[number].yawSpeed == 0 { self[number].yawSpeed = motion == .walks ? 20 : 10 }
        self[number].viewHeight = motion == .swims ? 10 : 25
        try beginDuty(of: number, in: &engine)
        guard appearsLater else { return }
        engine[number].solidity = .none
        self[number].movement = .none
        engine[number].flags.insert(.hidden)
        self[number].nextThink = 0
        self[number].use = .monsterAppear
    }

    /// Tells the operator if a monster is stuck in a wall.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func checkPlace(
        of number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard try !walk(number, toward: 0, by: 0, in: &engine) else { return }
        let place = engine[number].state.origin.consoleText
        engine.log("\(self[number].className ?? "") in solid at \(place)\n")
    }

    /// Lets a monster stand, or walk its path (`monster_start_go`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func beginDuty(of number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard self[number].health > 0 else { return }
        findCombatTarget(of: number, in: &engine)
        var hasPath = false
        if let target = self[number].keys.target {
            let goal = pickTarget(named: target, in: &engine)
            if let goal, self[goal].className == "path_corner" {
                hasPath = true
                self[number].goal = engine.reference(to: goal)
                self[number].moveTarget = self[number].goal
                self[number].idealYaw = (engine[goal].state.origin - engine[number].state.origin).yaw
                engine[number].state.angles.y = self[number].idealYaw
                try monster(number)?.walk(number, world: &self, engine: &engine)
                self[number].keys.target = nil
            } else {
                self[number].goal = nil
                self[number].moveTarget = nil
                if goal == nil {
                    let place = engine[number].state.origin.consoleText
                    engine.log("\(self[number].className ?? "") can't find target \(target) at \(place)\n")
                    self[number].keys.target = nil
                }
            }
        }
        if !hasPath {
            self[number].monster.pauseEnd = Self.endlessPause
            try monster(number)?.stand(number, world: &self, engine: &engine)
        }
        planNextFrame(.monster, for: number)
    }

    /// Finds out whether the target of a monster is where it should fight, and tells the operator of mistakes.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    private mutating func findCombatTarget(of number: EntityNumber, in engine: inout some GameEngine) {
        let name = self[number].className ?? ""
        let origin = engine[number].state.origin
        if let target = self[number].keys.target {
            var hasOther = false
            var hasCombatPoint = false
            var found: EntityNumber?
            while let next = entity(named: target, after: found, in: engine) {
                found = next
                if self[next].className == "point_combat" {
                    self[number].keys.combatTarget = target
                    hasCombatPoint = true
                } else {
                    hasOther = true
                }
            }
            if hasOther, self[number].keys.combatTarget != nil {
                engine.log("\(name) at \(origin.consoleText) has target with mixed types\n")
            }
            if hasCombatPoint { self[number].keys.target = nil }
        }
        guard let place = self[number].keys.combatTarget else { return }
        var found: EntityNumber?
        while let next = entity(named: place, after: found, in: engine) {
            found = next
            guard self[next].className != "point_combat" else { continue }
            let other = "\(self[next].className ?? "") at \(engine[next].state.origin.consoleText)"
            engine.log("\(name) at \(origin.consoleText) has a bad combattarget \(place) : \(other)\n")
        }
    }
}
