// SPDX-License-Identifier: GPL-2.0-or-later
// actor_use and target_actor_touch of id's game/m_actor.c.
import Quake2Foundation
import Quake2Networking

/// What an actor does at a corner of its path, as bits of `spawnflags` (`target_actor`).
private enum ActorCornerFlags {
    /// He jumps.
    static let jump: Int32 = 1

    /// He takes one shot. id never wrote it.
    static let shoot: Int32 = 2

    /// He attacks what the corner names, until one of them is dead.
    static let attack: Int32 = 4

    /// He stays where he is while he attacks.
    static let hold: Int32 = 16

    /// He goes on until his enemy is torn to pieces.
    static let brutal: Int32 = 32
}

extension GameWorld {
    /// Lets an actor begin his path (`actor_use`).
    ///
    /// - Parameters:
    ///   - number: The actor.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func startActor(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let name = self[number].keys.target
        let target = pickTarget(named: name, in: &engine)
        self[number].goal = target.map { engine.reference(to: $0) }
        self[number].moveTarget = self[number].goal
        self[number].keys.target = nil
        guard let target, self[target].className == "target_actor" else {
            let place = engine[number].state.origin.consoleText
            engine.log("\(self[number].className ?? "") has bad target \(name ?? "(null)") at \(place)\n")
            self[number].monster.pauseEnd = Self.endlessPause
            try StageActor.stand(number, world: &self, engine: &engine)
            return
        }
        self[number].idealYaw = (engine[target].state.origin - engine[number].state.origin).yaw
        engine[number].state.angles.y = self[number].idealYaw
        try StageActor.walk(number, world: &self, engine: &engine)
    }

    /// Lets an actor do what a corner of his path asks for, and sends him on (`target_actor_touch`).
    ///
    /// - Parameters:
    ///   - number: The corner.
    ///   - other: The actor.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchActorCorner(
        _ number: EntityNumber, by other: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard engine.entity(self[other].moveTarget) == number, engine.entity(self[other].enemy) == nil else { return }
        self[other].goal = nil
        self[other].moveTarget = nil
        if let message = self[number].keys.message {
            for index in 1...session.maximumPlayers {
                guard let player = EntityNumber(index), engine[player].isInUse else { continue }
                engine.print("\(StageActor.name(of: other)): \(message)\n", to: player, level: .chat)
            }
        }
        let flags = self[number].spawnFlags
        if flags & ActorCornerFlags.jump != 0 { jump(other, from: number, in: &engine) }
        if flags & ActorCornerFlags.shoot == 0, flags & ActorCornerFlags.attack != 0 {
            try attack(by: other, asToldBy: number, in: &engine)
        }
        // The corner may remove itself with its targets, and still sends the actor on.
        let target = self[number].keys.target
        if flags & (ActorCornerFlags.shoot | ActorCornerFlags.attack) == 0 {
            try usePathTarget(of: number, activator: other, in: &engine)
        }
        let next = pickTarget(named: target, in: &engine)
        self[other].moveTarget = next.map { engine.reference(to: $0) }
        if engine.entity(self[other].goal) == nil { self[other].goal = self[other].moveTarget }
        if let next {
            guard engine.entity(self[other].goal) == next else { return }
            self[other].idealYaw = (engine[next].state.origin - engine[other].state.origin).yaw
        } else if engine.entity(self[other].enemy) == nil {
            self[other].monster.pauseEnd = level.time + Self.endlessPause
            try monster(other)?.stand(other, world: &self, engine: &engine)
        }
    }

    /// Lets an actor jump at a corner.
    ///
    /// - Parameters:
    ///   - number: The actor.
    ///   - corner: The corner, which says how far and how high.
    ///   - engine: What the game can ask of the server.
    private mutating func jump(_ number: EntityNumber, from corner: EntityNumber, in engine: inout some GameEngine) {
        self[number].velocity.x = self[corner].moveDirection.x * self[corner].speed
        self[number].velocity.y = self[corner].moveDirection.y * self[corner].speed
        guard engine.entity(self[number].ground) != nil else { return }
        self[number].ground = nil
        self[number].velocity.z = self[corner].moveDirection.z
        engine.play("player/male/jump1.wav", of: number, on: .voice)
    }

    /// Lets an actor attack what a corner names.
    ///
    /// - Parameters:
    ///   - number: The actor.
    ///   - corner: The corner.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func attack(
        by number: EntityNumber, asToldBy corner: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let enemy = pickTarget(named: self[corner].keys.pathTarget, in: &engine) else { return }
        self[number].enemy = engine.reference(to: enemy)
        self[number].goal = self[number].enemy
        if self[corner].spawnFlags & ActorCornerFlags.brutal != 0 { self[number].monster.flags.insert(.isBrutal) }
        if self[corner].spawnFlags & ActorCornerFlags.hold != 0 {
            self[number].monster.flags.insert(.standsGround)
            try monster(number)?.stand(number, world: &self, engine: &engine)
        } else {
            try monster(number)?.run(number, world: &self, engine: &engine)
        }
    }
}
