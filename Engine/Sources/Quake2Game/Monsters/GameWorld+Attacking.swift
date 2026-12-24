// SPDX-License-Identifier: GPL-2.0-or-later
// FacingIdeal, M_CheckAttack, ai_run_melee, ai_run_missile, ai_run_slide and ai_checkattack of id's game/g_ai.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// What a monster knows of its enemy while it decides (`enemy_vis`, `enemy_range` and `enemy_yaw`).
///
/// ```swift
/// if world.enemyView.isVisible { try world.moveToGoal(number, by: 20, in: &engine) }
/// ```
struct EnemyView: Sendable, Hashable, Codable {
    /// Whether the monster sees it.
    var isVisible = false

    /// How far away it is.
    var distance = EnemyDistance.melee

    /// In which direction it is, in degrees.
    var yaw: Float = 0
}

extension GameWorld {
    /// Lets a monster deal with its enemy, if it can (`ai_checkattack`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it attacks or has no enemy any more, and doesn't run on.
    /// - Throws: `EngineError` if the level can't go on.
    @discardableResult
    mutating func dealWithEnemy(
        of number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        if engine.entity(self[number].goal) != nil {
            // It runs blindly to where it wants to fight.
            if self[number].monster.flags.contains(.runsToCombatPoint) { return false }
            if self[number].monster.flags.contains(.followsSound), !forgetsNoise(number, in: engine) {
                // It hasn't looked, and id's game took what the last monster that did had seen (bug B-9.22).
                enemyView.isVisible = false
                return false
            }
        }
        enemyView.isVisible = false
        if hasLostEnemy(number, in: engine), try !turnToOldEnemy(number, in: &engine) { return true }
        guard let enemy = engine.entity(self[number].enemy) else { return true }
        self[number].monster.raiseAlarm(at: level.time)
        enemyView.isVisible = isVisible(enemy, from: number, in: &engine)
        if enemyView.isVisible {
            self[number].monster.searchEnd = level.time + 5
            self[number].monster.lastSighting = engine[enemy].state.origin
        }
        enemyView.distance = distanceClass(from: number, to: enemy, in: engine)
        enemyView.yaw = (engine[enemy].state.origin - engine[number].state.origin).yaw
        switch self[number].monster.attackStyle {
        case .missile, .melee:
            try turnAndAttack(number, in: &engine)
            return true
        case .undecided, .straight, .sliding:
            guard enemyView.isVisible, let kind = monster(number) else { return false }
            return try kind.decideAttack(number, world: &self, engine: &engine)
        }
    }

    /// Lets a monster forget the noise that it follows, once that was too long ago.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if it goes on following the noise.
    private mutating func forgetsNoise(_ number: EntityNumber, in engine: borrowing some GameEngine) -> Bool {
        let enemy = engine.entity(self[number].enemy)
        if let enemy, level.time - self[enemy].teleportTime <= 5 {
            self[number].monster.raiseAlarm(at: level.time)
            return false
        }
        if engine.entity(self[number].goal) == enemy { self[number].goal = self[number].moveTarget }
        self[number].monster.flags.remove(.followsSound)
        if self[number].monster.flags.contains(.standsGroundForNow) {
            self[number].monster.flags.subtract([.standsGround, .standsGroundForNow])
        }
        return true
    }

    /// Returns whether a monster is through with its enemy: it is dead, gone, or alive again.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the monster needs another enemy.
    private mutating func hasLostEnemy(_ number: EntityNumber, in engine: borrowing some GameEngine) -> Bool {
        guard let enemy = engine.entity(self[number].enemy), engine[enemy].isInUse else { return true }
        let health = self[enemy].health
        if self[number].monster.flags.contains(.isMedic) {
            guard health > 0 else { return false }
            self[number].monster.flags.remove(.isMedic)
            return true
        }
        return health <= (self[number].monster.flags.contains(.isBrutal) ? -80 : 0)
    }

    /// Lets a monster that is through with its enemy go for the one before, or back to its path.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if it has no enemy any more.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func turnToOldEnemy(
        _ number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        self[number].enemy = nil
        if let old = engine.entity(self[number].oldEnemy), self[old].health > 0 {
            self[number].enemy = self[number].oldEnemy
            self[number].oldEnemy = nil
            try hunt(by: number, in: &engine)
            return true
        }
        if engine.entity(self[number].moveTarget) != nil {
            self[number].goal = self[number].moveTarget
            try monster(number)?.walk(number, world: &self, engine: &engine)
        } else {
            // Without the pause it would walk off to nowhere.
            self[number].monster.pauseEnd = level.time + 100_000_000
            try monster(number)?.stand(number, world: &self, engine: &engine)
        }
        return false
    }

    /// Lets a monster turn to its enemy, and attack once it faces it (`ai_run_melee` and `ai_run_missile`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func turnAndAttack(
        _ number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].idealYaw = enemyView.yaw
        turnToIdeal(number, in: &engine)
        let delta = Angle.wrapped(engine[number].state.angles.y - self[number].idealYaw)
        guard !(delta > 45 && delta < 315) else { return }
        if self[number].monster.attackStyle == .melee {
            try monster(number)?.hit(number, world: &self, engine: &engine)
        } else {
            try monster(number)?.attack(number, world: &self, engine: &engine)
        }
        self[number].monster.attackStyle = .straight
    }

    /// Lets a monster go around its enemy, and the other way when something stops it (`ai_run_slide`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - distance: How far it steps.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func circleEnemy(
        _ number: EntityNumber, by distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].idealYaw = enemyView.yaw
        turnToIdeal(number, in: &engine)
        let side: Float = self[number].monster.circlesLeft ? 90 : -90
        if try walk(number, toward: self[number].idealYaw + side, by: distance, in: &engine) { return }
        self[number].monster.circlesLeft.toggle()
        try walk(number, toward: self[number].idealYaw - side, by: distance, in: &engine)
    }

    /// Decides by chance whether a monster attacks an enemy whom it sees (`M_CheckAttack`).
    ///
    /// - Parameters:
    ///   - number: The monster, which has an enemy.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it attacks from the next frame on.
    public mutating func decideAttack(of number: EntityNumber, in engine: inout some GameEngine) -> Bool {
        guard let kind = monster(number), let enemy = engine.entity(self[number].enemy) else { return false }
        if self[enemy].health > 0 {
            guard hasClearShot(number, at: enemy, in: &engine) else { return false }
        }
        let skill = engine.value(of: "skill")
        if enemyView.distance == .melee {
            // In an easy game it hits only one time in four.
            if skill == 0, random.next() & 3 != 0 { return false }
            guard !kind.abilities.isDisjoint(with: [.hits, .shoots]) else { return false }
            self[number].monster.attackStyle = kind.abilities.contains(.hits) ? .melee : .missile
            return true
        }
        guard kind.abilities.contains(.shoots), level.time >= self[number].monster.nextAttack,
            enemyView.distance != .far
        else { return false }
        var chance: Float = enemyView.distance == .near ? 0.1 : 0.02
        if self[number].monster.flags.contains(.standsGround) { chance = 0.4 }
        if skill == 0 { chance *= 0.5 } else if skill >= 2 { chance *= 2 }
        if random.unitValue() < chance {
            self[number].monster.attackStyle = .missile
            self[number].monster.nextAttack = level.time + 2 * random.unitValue()
            return true
        }
        if self[number].flags.contains(.flies) {
            self[number].monster.attackStyle = Double(random.unitValue()) < 0.3 ? .sliding : .straight
        }
        return false
    }

    /// Returns whether nothing is between the eyes of a monster and those of its enemy.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - enemy: The enemy.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if a wall or another monster is in the way.
    func hasClearShot(
        _ number: EntityNumber, at enemy: EntityNumber, in engine: inout some GameEngine
    ) -> Bool {
        let mask: Contents = [.solid, .monster, .slime, .lava, .window]
        let hit = Self.trace(
            from: eyes(of: number, in: engine), to: eyes(of: enemy, in: engine), passing: number, mask, in: &engine)
        return hit.entity == enemy
    }
}
