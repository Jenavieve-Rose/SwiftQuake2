// SPDX-License-Identifier: GPL-2.0-or-later
// M_ReactToDamage of id's game/g_combat.c, and monster_death_use of g_monster.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Anger

    /// Lets a monster that was hit, and is still alive, get angry and feel the pain.
    ///
    /// A ducking monster feels none.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - hit: The hit.
    ///   - damage: How much health it cost, which can be nothing.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func provoke(
        _ number: EntityNumber, by hit: Hit, damage: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        if let attacker = hit.attacker { try getAngry(number, at: attacker, in: &engine) }
        guard !self[number].monster.flags.contains(.isDucking), damage != 0, let action = self[number].pain else {
            return
        }
        try feelPain(number, by: hit, damage: damage, action, in: &engine)
        // In a nightmare game monsters rarely show pain.
        if engine.value(of: "skill") == 3 { self[number].nextPain = level.time + 5 }
    }

    /// Lets a monster go for whoever hurt it, or for that one's enemy (`M_ReactToDamage`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - attacker: Who hurt it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func getAngry(
        _ number: EntityNumber, at attacker: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard isPlayer(attacker) || engine[attacker].flags.contains(.monster) else { return }
        let enemy = engine.entity(self[number].enemy)
        guard attacker != number, attacker != enemy else { return }
        if self[number].monster.flags.contains(.isFriend),
            isPlayer(attacker) || self[attacker].monster.flags.contains(.isFriend)
        {
            return
        }
        if isPlayer(attacker) {
            self[number].monster.flags.remove(.followsSound)
            if let enemy, isPlayer(enemy) {
                // Another player hurt it. It changes over only if it doesn't see the one it is after.
                if isVisible(enemy, from: number, in: &engine) {
                    self[number].oldEnemy = engine.reference(to: attacker)
                    return
                }
                self[number].oldEnemy = self[number].enemy
            }
            leavePatient(of: number, in: &engine)
            try change(number, toEnemy: attacker, in: &engine)
            return
        }
        let other = engine.entity(self[attacker].enemy)
        let target: EntityNumber
        if canTakeOffence(number, at: attacker) || other == number {
            target = attacker
        } else if let other {
            // It helps the one who hit it by mistake.
            target = other
        } else {
            return
        }
        leavePatient(of: number, in: &engine)
        if let enemy, isPlayer(enemy) { self[number].oldEnemy = self[number].enemy }
        try change(number, toEnemy: target, in: &engine)
    }

    /// Returns whether a monster takes a hit by another one personally.
    ///
    /// It does if the other moves as it does and is of another kind, except for the big ones, who hit too many.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - attacker: The other.
    /// - Returns: `true` if it goes for the other whether that one meant it or not.
    private func canTakeOffence(_ number: EntityNumber, at attacker: EntityNumber) -> Bool {
        let ways: EntityFlags = [.flies, .swims]
        let name = self[attacker].className
        return self[number].flags.intersection(ways) == self[attacker].flags.intersection(ways)
            && self[number].className != name
            && !["monster_tank", "monster_supertank", "monster_makron", "monster_jorg"].contains(name)
    }

    /// Lets a monster go for a new enemy, unless it is ducking.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - enemy: The enemy.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func change(
        _ number: EntityNumber, toEnemy enemy: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].enemy = engine.reference(to: enemy)
        if !self[number].monster.flags.contains(.isDucking) { try startFight(of: number, in: &engine) }
    }

    /// Lets a medic leave the body that it was about to revive (bug B-9.14).
    ///
    /// id's code left the body marked as the medic's, so that no one could revive it any more, and glowing.
    ///
    /// - Parameters:
    ///   - number: The medic. Nothing happens to other monsters.
    ///   - engine: What the game can ask of the server.
    public mutating func leavePatient(of number: EntityNumber, in engine: inout some GameEngine) {
        guard self[number].monster.flags.contains(.isMedic) else { return }
        self[number].monster.flags.remove(.isMedic)
        guard let patient = engine.entity(self[number].enemy), engine.entity(engine[patient].owner) == number else {
            return
        }
        engine[patient].owner = nil
        self[patient].monster.flags.remove(.isBeingRevived)
    }

    // MARK: Death

    /// Lets a dying monster drop what it carries and set off its targets (`monster_death_use`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func leaveBehind(by number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].flags.subtract([.flies, .swims])
        self[number].monster.flags.formIntersection(.isFriend)
        if let item = self[number].item {
            try throwItem(item, from: number, in: &engine)
            self[number].item = nil
        }
        if let target = self[number].keys.deathTarget { self[number].keys.target = target }
        guard self[number].keys.target != nil else { return }
        try useTargets(of: number, activator: engine.entity(self[number].enemy), in: &engine)
    }
}
