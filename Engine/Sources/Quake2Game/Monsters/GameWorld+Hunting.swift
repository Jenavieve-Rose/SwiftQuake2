// SPDX-License-Identifier: GPL-2.0-or-later
// ai_run of id's game/g_ai.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets a monster go for its enemy, whom it may have lost sight of (`ai_run`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - distance: How far it steps.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func pursue(
        by number: EntityNumber, _ distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        if self[number].monster.flags.contains(.runsToCombatPoint) {
            try moveToGoal(number, by: distance, in: &engine)
            return
        }
        if self[number].monster.flags.contains(.followsSound), let noise = engine.entity(self[number].enemy) {
            guard try follow(noise, by: number, distance, in: &engine) else { return }
        }
        if try dealWithEnemy(of: number, in: &engine) { return }
        if self[number].monster.attackStyle == .sliding {
            try circleEnemy(number, by: distance, in: &engine)
            return
        }
        if enemyView.isVisible {
            try moveToGoal(number, by: distance, in: &engine)
            guard engine[number].isInUse, let enemy = engine.entity(self[number].enemy) else { return }
            self[number].monster.flags.remove(.hasLostSight)
            self[number].monster.lastSighting = engine[enemy].state.origin
            self[number].monster.trailTime = level.time
            return
        }
        // With several players it goes for another one whom it sees.
        if engine.isCooperative, try findEnemy(for: number, in: &engine) { return }
        let searchEnd = self[number].monster.searchEnd
        if searchEnd != 0, level.time > searchEnd + 20 {
            try moveToGoal(number, by: distance, in: &engine)
            guard engine[number].isInUse else { return }
            self[number].monster.searchEnd = 0
            return
        }
        try search(by: number, distance, in: &engine)
    }

    /// Lets a monster go to where it heard something.
    ///
    /// - Parameters:
    ///   - noise: The mark of the noise.
    ///   - number: The monster.
    ///   - distance: How far it steps.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if it has noticed something, and may attack.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func follow(
        _ noise: EntityNumber, by number: EntityNumber, _ distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        if (engine[number].state.origin - engine[noise].state.origin).length < 64 {
            self[number].monster.flags.formUnion([.standsGround, .standsGroundForNow])
            try monster(number)?.stand(number, world: &self, engine: &engine)
            return false
        }
        try moveToGoal(number, by: distance, in: &engine)
        guard engine[number].isInUse else { return false }
        return try findEnemy(for: number, in: &engine)
    }

    // MARK: Out of sight

    /// Lets a monster search for an enemy whom it doesn't see any more.
    ///
    /// It goes to where it last saw the enemy, then from mark to mark of the player's trail, and around corners on
    /// the way. A new entity stands for the place while it takes the step, as in id's code: the places of the
    /// entities depend on it.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - distance: How far it steps.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func search(
        by number: EntityNumber, _ distance: Float, in engine: inout some GameEngine
    ) throws(EngineError) {
        let savedGoal = self[number].goal
        let goal = try spawn(in: &engine)
        self[number].goal = engine.reference(to: goal)
        let isNewPlace = chooseNextPlace(for: number, in: &engine)
        var distance = distance
        let away = (engine[number].state.origin - self[number].monster.lastSighting).length
        if away <= distance {
            self[number].monster.flags.insert(.followsTrail)
            distance = away
        }
        engine[goal].state.origin = self[number].monster.lastSighting
        if isNewPlace { lookForWayAround(number, to: goal, in: &engine) }
        try moveToGoal(number, by: distance, in: &engine)
        free(goal, in: &engine)
        if engine[number].isInUse { self[number].goal = savedGoal }
    }

    /// Chooses the place to which a searching monster goes, if it has just lost its enemy or reached the last place.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the place is a new one.
    private mutating func chooseNextPlace(for number: EntityNumber, in engine: inout some GameEngine) -> Bool {
        var isNew = false
        if !self[number].monster.flags.contains(.hasLostSight) {
            self[number].monster.flags.formUnion([.hasLostSight, .goesToLastSighting])
            self[number].monster.flags.subtract([.followsTrail, .goesAroundCorner])
            isNew = true
        }
        guard self[number].monster.flags.contains(.followsTrail) else { return isNew }
        self[number].monster.flags.remove(.followsTrail)
        // It has come this far, so it goes on for a while.
        self[number].monster.searchEnd = level.time + 5
        let mark: EntityNumber?
        let trailTime = self[number].monster.trailTime
        if self[number].monster.flags.contains(.goesAroundCorner) {
            self[number].monster.flags.remove(.goesAroundCorner)
            self[number].monster.lastSighting = self[number].monster.savedGoal
            return true
        } else if self[number].monster.flags.contains(.goesToLastSighting) {
            self[number].monster.flags.remove(.goesToLastSighting)
            mark = firstTrailMark(for: number, since: trailTime, in: &engine)
        } else {
            mark = nextTrailMark(since: trailTime, in: engine)
        }
        guard let mark else { return isNew }
        self[number].monster.lastSighting = engine[mark].state.origin
        self[number].monster.trailTime = self[mark].timestamp
        self[number].idealYaw = engine[mark].state.angles.y
        engine[number].state.angles.y = self[number].idealYaw
        return true
    }

    /// Lets a monster go past a corner that is between it and the place for which it is making.
    ///
    /// It tries 16 units to the left and to the right, and goes there first if it gets further that way.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - goal: The entity that stands for the place.
    ///   - engine: What the game can ask of the server.
    private mutating func lookForWayAround(
        _ number: EntityNumber, to goal: EntityNumber, in engine: inout some GameEngine
    ) {
        let origin = engine[number].state.origin
        let straight = way(of: number, to: self[number].monster.lastSighting, in: &engine)
        guard straight < 1 else { return }
        let toGoal = engine[goal].state.origin - origin
        let length = toGoal.length
        let reach = length * ((straight + 1) / 2)
        self[number].idealYaw = toGoal.yaw
        engine[number].state.angles.y = self[number].idealYaw
        let axes = AngleAxes(angles: engine[number].state.angles)
        func place(_ distance: Float, _ side: Float) -> SIMD3<Float> {
            origin.projected(by: SIMD3(distance, side, 0), along: axes)
        }
        let left = way(of: number, to: place(reach, -16), in: &engine)
        let right = way(of: number, to: place(reach, 16), in: &engine)
        let middle = length * straight / reach
        let side: Float
        let share: Float
        if left >= middle, left > right {
            (side, share) = (-16, left)
        } else if right >= middle, right > left {
            (side, share) = (16, right)
        } else {
            return
        }
        // If that way isn't free either, it goes half of it and looks again.
        let target = place(share < 1 ? Float(Double(reach * share) * 0.5) : reach, side)
        self[number].monster.savedGoal = self[number].monster.lastSighting
        self[number].monster.flags.insert(.goesAroundCorner)
        engine[goal].state.origin = target
        self[number].monster.lastSighting = target
        self[number].idealYaw = (target - origin).yaw
        engine[number].state.angles.y = self[number].idealYaw
    }

    /// Returns how much of the way to a place is free.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - place: The place.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The share of the way, from 0 to 1.
    private func way(
        of number: EntityNumber, to place: SIMD3<Float>, in engine: inout some GameEngine
    ) -> Float {
        let query = TraceQuery(
            from: engine[number].state.origin, to: place, box: engine[number].box, mask: .playerSolidMask)
        return engine.trace(query, passing: number).trace.fraction
    }
}
