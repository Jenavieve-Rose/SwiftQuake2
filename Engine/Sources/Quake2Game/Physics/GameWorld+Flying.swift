// SPDX-License-Identifier: GPL-2.0-or-later
// SV_PushEntity and SV_Physics_Toss of id's game/g_phys.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Moves something that flies, falls or bounces, until it lies on the ground (`SV_Physics_Toss`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func runFlying(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        try runThink(number, in: &engine)
        guard !self[number].flags.contains(.followsTeam) else { return }
        if self[number].velocity.z > 0 { self[number].ground = nil }
        if let ground = engine.entity(self[number].ground), engine[ground].isInUse { return }
        self[number].ground = nil
        let oldOrigin = engine[number].state.origin
        limitVelocity(of: number, in: engine)
        if self[number].movement != .fly, self[number].movement != .flyMissile { addGravity(to: number, in: engine) }
        turn(number, in: &engine)
        let hit = try pushEntity(number, by: Self.frameTime * self[number].velocity, in: &engine)
        guard engine[number].isInUse else { return }
        if hit.trace.fraction < 1 { land(number, on: hit, in: engine) }
        checkLiquid(of: number, from: oldOrigin, in: &engine)
        var follower = engine.entity(self[number].nextInTeam)
        while let part = follower {
            engine.move(part, to: engine[number].state.origin)
            follower = engine.entity(self[part].nextInTeam)
        }
    }

    /// Moves an entity a little way, and lets it touch what it meets (`SV_PushEntity`).
    ///
    /// If it runs into something that goes away because of it, it tries again.
    ///
    /// - Parameters:
    ///   - number: The entity, whose velocity doesn't change.
    ///   - distance: The way.
    ///   - engine: What the game can ask of the server.
    /// - Returns: How far it came, and what it hit.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func pushEntity(
        _ number: EntityNumber, by distance: SIMD3<Float>, in engine: inout some GameEngine
    ) throws(EngineError) -> MovementContact<EntityNumber> {
        let start = engine[number].state.origin
        let end = start + distance
        while true {
            let mask = moveMask(of: number, in: engine)
            let query = TraceQuery(from: start, to: end, box: engine[number].box, mask: mask)
            let hit = engine.trace(query, passing: number)
            engine.move(number, to: hit.trace.end)
            if hit.trace.fraction != 1 {
                let other = hit.entity ?? .world
                try collide(number, with: other, hit.trace, in: &engine)
                if !engine[other].isInUse, engine[number].isInUse {
                    engine.move(number, to: start)
                    continue
                }
            }
            if engine[number].isInUse { try touchTriggers(with: number, in: &engine) }
            return hit
        }
    }

    /// Lets a thing that hit something slide or bounce, or lie still if that was the ground.
    ///
    /// - Parameters:
    ///   - number: The thing.
    ///   - hit: What it hit.
    ///   - engine: What the game can ask of the server.
    private mutating func land(
        _ number: EntityNumber, on hit: MovementContact<EntityNumber>, in engine: borrowing some GameEngine
    ) {
        let bounces = self[number].movement == .bounce
        let velocity = Self.clipped(self[number].velocity, by: hit.trace.normal, bounce: bounces ? 1.5 : 1)
        self[number].velocity = velocity
        guard Double(hit.trace.normal.z) > 0.7, velocity.z < 60 || !bounces else { return }
        stand(number, on: hit.entity ?? .world, in: engine)
        self[number].velocity = .zero
        self[number].angularVelocity = .zero
    }

    /// Notes on what an entity stands.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - ground: What it stands on.
    ///   - engine: What the game can ask of the server.
    mutating func stand(_ number: EntityNumber, on ground: EntityNumber, in engine: borrowing some GameEngine) {
        self[number].ground = engine.reference(to: ground)
        self[number].groundLinkCount = engine[ground].linkCount
    }

    /// Notes whether a thing is in a liquid, and lets it splash when that changes.
    ///
    /// - Parameters:
    ///   - number: The thing.
    ///   - oldOrigin: Where it was before it moved.
    ///   - engine: What the game can ask of the server.
    private mutating func checkLiquid(
        of number: EntityNumber, from oldOrigin: SIMD3<Float>, in engine: inout some GameEngine
    ) {
        let wasInLiquid = !self[number].liquid.isDisjoint(with: .waterMask)
        let origin = engine[number].state.origin
        self[number].liquid = engine.contents(at: origin)
        let isInLiquid = !self[number].liquid.isDisjoint(with: .waterMask)
        self[number].liquidDepth = isInLiquid ? 1 : 0
        guard wasInLiquid != isInLiquid else { return }
        let splash = engine.soundIndex(named: "misc/h2ohit1.wav")
        engine.play(SoundRequest(splash, of: .world, at: isInLiquid ? oldOrigin : origin))
    }
}
