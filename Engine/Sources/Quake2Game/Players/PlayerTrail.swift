// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/p_trail.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// The last places where a player was seen, which monsters follow.
///
/// Each place is an entity that players don't see. The level makes them all at its beginning, and the oldest one is
/// used again for each new place. There is no trail in a deathmatch.
///
/// ```swift
/// if let mark = level.trail.lastMark { world.isVisible(mark, from: player, in: &engine) }
/// ```
public struct PlayerTrail: Sendable, Hashable, Codable {
    /// How many places are kept (`TRAIL_LENGTH`).
    public static let length = 8

    /// The entities, or none if there is no trail (`trail`).
    public var marks: [EntityReference] = []

    /// Which of them is used next, and so is the oldest (`trail_head`).
    public var head = 0

    /// The newest place, or `nil` if there is no trail (`PlayerTrail_LastSpot`).
    public var lastMark: EntityReference? {
        marks.isEmpty ? nil : marks[(head + marks.count - 1) % marks.count]
    }

    /// Creates a trail without places.
    public init() {}
}

extension GameWorld {
    /// Makes the places of the trail (`PlayerTrail_Init`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    mutating func placeTrail(in engine: inout some GameEngine) throws(EngineError) {
        guard !engine.isDeathmatch else { return }
        level.trail = PlayerTrail()
        for _ in 0..<PlayerTrail.length {
            let mark = try spawn(in: &engine)
            self[mark].className = "player_trail"
            level.trail.marks.append(engine.reference(to: mark))
        }
    }

    /// Adds the place where a player has just been, once the newest one can't be seen any more.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func extendTrail(of player: EntityNumber, in engine: inout some GameEngine) {
        guard let last = engine.entity(level.trail.lastMark) else { return }
        if !isVisible(last, from: player, in: &engine) {
            addToTrail(engine[player].state.oldOrigin, in: &engine)
        }
    }

    /// Adds a place to the trail (`PlayerTrail_Add`).
    ///
    /// - Parameters:
    ///   - place: The place.
    ///   - engine: What the game can ask of the server.
    private mutating func addToTrail(_ place: SIMD3<Float>, in engine: inout some GameEngine) {
        let trail = level.trail
        guard let last = engine.entity(trail.lastMark), let mark = engine.entity(trail.marks[trail.head]) else {
            return
        }
        engine[mark].state.origin = place
        self[mark].timestamp = level.time
        engine[mark].state.angles.y = (place - engine[last].state.origin).yaw
        level.trail.head = (trail.head + 1) % trail.marks.count
    }

    /// Returns the first place that a monster who has lost a player should go to (`PlayerTrail_PickFirst`).
    ///
    /// - Parameters:
    ///   - monster: The monster.
    ///   - time: When the player was at the last place that the monster knows (`trail_time`).
    ///   - engine: What the game can ask of the server.
    /// - Returns: The oldest place since then or the one before it, whichever the monster can see.
    func firstTrailMark(
        for monster: EntityNumber, since time: Float, in engine: inout some GameEngine
    ) -> EntityNumber? {
        guard let index = trailIndex(since: time, in: engine) else { return nil }
        let marks = level.trail.marks
        let mark = engine.entity(marks[index])
        if let mark, isVisible(mark, from: monster, in: &engine) { return mark }
        if let earlier = engine.entity(marks[(index + marks.count - 1) % marks.count]),
            isVisible(earlier, from: monster, in: &engine)
        {
            return earlier
        }
        return mark
    }

    /// Returns the next place that a monster on the trail should go to (`PlayerTrail_PickNext`).
    ///
    /// - Parameters:
    ///   - time: When the player was at the place that the monster has reached (`trail_time`).
    ///   - engine: What the game can ask of the server.
    /// - Returns: The oldest place since then, or `nil` if there is no trail.
    func nextTrailMark(since time: Float, in engine: borrowing some GameEngine) -> EntityNumber? {
        guard let index = trailIndex(since: time, in: engine) else { return nil }
        return engine.entity(level.trail.marks[index])
    }

    /// Returns which place of the trail is the oldest since a time.
    ///
    /// - Parameters:
    ///   - time: The time.
    ///   - engine: What the game can ask of the server.
    /// - Returns: Its position, or the oldest of all if none is newer; `nil` without a trail.
    private func trailIndex(since time: Float, in engine: borrowing some GameEngine) -> Int? {
        let trail = level.trail
        guard !trail.marks.isEmpty else { return nil }
        for step in 0..<trail.marks.count {
            let index = (trail.head + step) % trail.marks.count
            guard let mark = engine.entity(trail.marks[index]) else { continue }
            if self[mark].timestamp > time { return index }
        }
        return trail.head
    }

    /// Returns whether an entity can be seen from the eyes of another (`visible` in `g_ai.c`).
    ///
    /// - Parameters:
    ///   - other: What is looked at.
    ///   - number: Who looks.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if nothing solid, no slime and no lava is between them.
    func isVisible(
        _ other: EntityNumber, from number: EntityNumber, in engine: inout some GameEngine
    ) -> Bool {
        let start = engine[number].state.origin + SIMD3(0, 0, Float(self[number].viewHeight))
        let end = engine[other].state.origin + SIMD3(0, 0, Float(self[other].viewHeight))
        return Self.trace(from: start, to: end, passing: number, .opaqueMask, in: &engine).trace.fraction == 1
    }
}
