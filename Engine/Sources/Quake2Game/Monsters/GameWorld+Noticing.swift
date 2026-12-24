// SPDX-License-Identifier: GPL-2.0-or-later
// range, HuntTarget, FoundTarget and FindTarget of id's game/g_ai.c.
import Quake2Assets
import Quake2Foundation
import Quake2Networking

/// How far away an enemy is, as the monsters see it (`RANGE_`).
///
/// ```swift
/// if world.distanceClass(from: tank, to: player, in: engine) == .melee { … }
/// ```
public enum EnemyDistance: Int32, Comparable, Sendable, Codable {
    /// Within reach of a blow (`RANGE_MELEE`).
    case melee

    /// Less than 500 units (`RANGE_NEAR`).
    case near

    /// Less than 1,000 units (`RANGE_MID`).
    case middle

    /// Further away, where it isn't noticed (`RANGE_FAR`).
    case far

    /// How far a blow reaches (`MELEE_DISTANCE`).
    static let reach: Float = 80

    /// Returns `true` if one distance is shorter than another; otherwise, `false`.
    ///
    /// - Parameters:
    ///   - left: The one.
    ///   - right: The other.
    /// - Returns: `true` if `left` is shorter.
    public static func < (left: Self, right: Self) -> Bool {
        left.rawValue < right.rawValue
    }
}

extension GameWorld {
    /// Returns how far an entity is from another, as the monsters see it (`range`).
    ///
    /// - Parameters:
    ///   - number: The one entity.
    ///   - other: The other.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The distance of their origins as a class.
    public func distanceClass(
        from number: EntityNumber, to other: EntityNumber, in engine: borrowing some GameEngine
    ) -> EnemyDistance {
        let distance = (engine[number].state.origin - engine[other].state.origin).length
        return distance < EnemyDistance.reach ? .melee : distance < 500 ? .near : distance < 1000 ? .middle : .far
    }

    // MARK: Going for an enemy

    /// Lets a monster go for its enemy (`HuntTarget`).
    ///
    /// - Parameters:
    ///   - number: The monster, which has an enemy.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func hunt(by number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].goal = self[number].enemy
        if self[number].monster.flags.contains(.standsGround) {
            try monster(number)?.stand(number, world: &self, engine: &engine)
        } else {
            try monster(number)?.run(number, world: &self, engine: &engine)
        }
        guard let enemy = engine.entity(self[number].enemy) else { return }
        self[number].idealYaw = (engine[enemy].state.origin - engine[number].state.origin).yaw
        // It waits a while before its first attack.
        if !self[number].monster.flags.contains(.standsGround) { self[number].monster.nextAttack = level.time + 1 }
    }

    /// Lets a monster react to its new enemy, and wakes the others (`FoundTarget`).
    ///
    /// The monster runs to the place where it wants to fight if the map names one, and otherwise at its enemy.
    ///
    /// - Parameters:
    ///   - number: The monster, which has an enemy.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func startFight(of number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard let enemy = engine.entity(self[number].enemy) else { return }
        if isPlayer(enemy) {
            level.alarm = MonsterAlarm(source: engine.reference(to: number), frame: level.frameNumber)
            self[number].lightLevel = 128
        }
        self[number].monster.raiseAlarm(at: level.time)
        self[number].monster.lastSighting = engine[enemy].state.origin
        self[number].monster.trailTime = level.time
        guard let place = self[number].keys.combatTarget else {
            try hunt(by: number, in: &engine)
            return
        }
        let point = pickTarget(named: place, in: &engine)
        self[number].moveTarget = point.map { engine.reference(to: $0) } ?? self[number].enemy
        self[number].goal = self[number].moveTarget
        guard let point else {
            try hunt(by: number, in: &engine)
            let origin = engine[number].state.origin.consoleText
            engine.log("\(self[number].className ?? "") at \(origin), combattarget \(place) not found\n")
            return
        }
        // The monster goes there only once, and no one else does.
        self[number].keys.combatTarget = nil
        self[number].monster.flags.insert(.runsToCombatPoint)
        self[point].keys.name = nil
        self[number].monster.pauseEnd = 0
        try monster(number)?.run(number, world: &self, engine: &engine)
    }

    // MARK: Looking for an enemy

    /// Lets a monster without an enemy look for one (`FindTarget`).
    ///
    /// In each frame it asks only for one: a monster that has just seen a player, a noise, or the player whose turn
    /// it is.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it goes for an enemy or a noise.
    /// - Throws: `EngineError` if the level can't go on.
    @discardableResult
    mutating func findEnemy(for number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) -> Bool {
        guard self[number].monster.flags.isDisjoint(with: [.isFriend, .runsToCombatPoint]),
            let (found, isHeard) = candidate(for: number, in: engine), engine[found].isInUse
        else { return false }
        let enemy = engine.entity(self[number].enemy)
        if found == enemy { return true }
        guard canBeEnemy(found, isHeard: isHeard, in: engine) else { return false }
        if isHeard {
            guard hears(number, found, in: &engine) else { return false }
            self[number].idealYaw = (engine[found].state.origin - engine[number].state.origin).yaw
            turnToIdeal(number, in: &engine)
            // It goes after the noise for a while and hopes to find the player.
            self[number].monster.flags.insert(.followsSound)
            self[number].enemy = engine.reference(to: found)
        } else {
            guard sees(number, found, in: &engine) else { return false }
            self[number].monster.flags.remove(.followsSound)
            let player = isPlayer(found) ? found : engine.entity(self[found].enemy)
            guard let player, isPlayer(player) else {
                self[number].enemy = nil
                return false
            }
            self[number].enemy = engine.reference(to: player)
        }
        try startFight(of: number, in: &engine)
        if !self[number].monster.flags.contains(.followsSound), engine.entity(self[number].enemy) != nil {
            try monster(number)?.greet(number, world: &self, engine: &engine)
        }
        return true
    }

    /// Returns whom a monster checks in this frame.
    ///
    /// A monster that lies in ambush (the first of its map's choices) doesn't react to others or to shots that hit.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The entity, and whether the monster can only hear it; or `nil` for no one.
    private func candidate(
        for number: EntityNumber, in engine: borrowing some GameEngine
    ) -> (entity: EntityNumber, isHeard: Bool)? {
        let isInAmbush = self[number].spawnFlags & 1 != 0
        let lastFrame = level.frameNumber - 1
        let enemy = engine.entity(self[number].enemy)
        if level.alarm.frame >= lastFrame, !isInAmbush {
            guard let other = engine.entity(level.alarm.source), engine.entity(self[other].enemy) != enemy else {
                return nil
            }
            return (other, false)
        }
        if level.noise.frame >= lastFrame { return engine.entity(level.noise.source).map { ($0, true) } }
        if enemy == nil, level.impactNoise.frame >= lastFrame, !isInAmbush {
            return engine.entity(level.impactNoise.source).map { ($0, true) }
        }
        return engine.entity(level.sightClient).map { ($0, false) }
    }

    /// Returns whether an entity leads to a player who can be attacked.
    ///
    /// - Parameters:
    ///   - number: A player, a monster or the mark of a noise.
    ///   - isHeard: Whether it was heard.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if a cheat hides the player, or if there is none.
    private func canBeEnemy(
        _ number: EntityNumber, isHeard: Bool, in engine: borrowing some GameEngine
    ) -> Bool {
        let player: EntityNumber?
        if isPlayer(number) {
            player = number
        } else if engine[number].flags.contains(.monster) {
            player = engine.entity(self[number].enemy)
        } else {
            player = isHeard ? engine.entity(engine[number].owner) : nil
        }
        return player.map { !self[$0].flags.contains(.noTarget) } ?? false
    }

    /// Returns whether a monster sees an entity that it isn't looking for.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - other: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the entity is near enough, in the light and in front of the monster.
    private func sees(_ number: EntityNumber, _ other: EntityNumber, in engine: inout some GameEngine) -> Bool {
        let distance = distanceClass(from: number, to: other, in: engine)
        guard distance != .far, self[other].lightLevel > 5, isVisible(other, from: number, in: &engine) else {
            return false
        }
        let needsFront = distance == .middle || distance == .near && Float(self[other].monster.alarmEnd) < level.time
        return !needsFront || isInFront(engine[other].state.origin, of: number, in: engine)
    }

    /// Returns whether a monster hears a noise.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - noise: The mark of the noise.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the noise is near enough and no closed door is between them.
    private func hears(_ number: EntityNumber, _ noise: EntityNumber, in engine: inout some GameEngine) -> Bool {
        let place = engine[noise].state.origin
        let origin = engine[number].state.origin
        if self[number].spawnFlags & 1 != 0 {
            guard isVisible(noise, from: number, in: &engine) else { return false }
        } else {
            guard engine.isNoticeable(origin, from: place, by: .hearing) else { return false }
        }
        guard (place - origin).length <= 1000 else { return false }
        let area = engine[number].area
        let other = engine[noise].area
        return area == other || engine.areConnected(area, other)
    }
}
