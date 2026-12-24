// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_actor.c.
import Quake2Foundation
import Quake2Networking

/// The behaviour of an actor (`misc_actor`), who fights on the player's side.
///
/// An actor goes from one `target_actor` to the next once something has set it off. No map of the retail game has one.
///
/// ```swift
/// try StageActor.spawn(number, world: &world, engine: &engine)
/// ```
enum StageActor: Monster {
    static let abilities: MonsterAbilities = .shoots

    /// What the actors are called, one after the other by their numbers (`actor_names`).
    private static let names = [
        "Hellrot", "Tokay", "Killme", "Disruptor", "Adrianator", "Rambear", "Titus", "Bitterman",
    ]

    /// What an actor says to a player who has hit him (`messages`).
    private static let complaints = ["Watch it", "#$@*&", "Idiot", "Check your targets"]

    /// Returns what an actor is called.
    ///
    /// - Parameter number: The actor.
    /// - Returns: The name.
    static func name(of number: EntityNumber) -> String {
        names[number.index % names.count]
    }

    /// Makes an entity an actor, who does nothing until something sets him off (`SP_misc_actor`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func spawn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        let name = world[number].className ?? ""
        let place = engine[number].state.origin.consoleText
        guard world[number].keys.name != nil else {
            engine.log("untargeted \(name) at \(place)\n")
            return world.free(number, in: &engine)
        }
        guard world[number].keys.target != nil else {
            engine.log("\(name) with no target at \(place)\n")
            return world.free(number, in: &engine)
        }
        let health = world[number].health
        let body = MonsterBody(
            model: engine.modelIndex(named: "players/male/tris.md2"),
            box: BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32)), health: health == 0 ? 100 : health,
            gibHealth: 0, mass: 200)
        world[number].monster.flags.insert(.isFriend)
        begin(number, as: .actor, body, with: .stand, world: &world, engine: &engine)
        world[number].use = .actor
    }

    static func perform(
        _ act: Act, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        switch act {
        case .run: try run(number, world: &world, engine: &engine)
        case .fire:
            try fire(number, world: &world, engine: &engine)
            world.holdUntilPauseEnds(number)
        case .lieDead:
            let box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, -8))
            world.lieDead(number, box: box, in: &engine)
        }
    }

    // MARK: Getting about

    static func stand(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.stand, by: number, world: &world)
        guard world.level.time < 1 else { return }
        let frames = pictures(of: .stand).frames
        engine[number].state.frame = frames.lowerBound + UInt16(Int(world.random.next()) % frames.count)
    }

    static func walk(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.walk, by: number, world: &world)
    }

    static func run(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world.level.time < world[number].nextPain, engine.entity(world[number].enemy) == nil {
            if engine.entity(world[number].moveTarget) != nil {
                try walk(number, world: &world, engine: &engine)
            } else {
                try stand(number, world: &world, engine: &engine)
            }
        } else if world[number].monster.flags.contains(.standsGround) {
            try stand(number, world: &world, engine: &engine)
        } else {
            begin(.run, by: number, world: &world)
        }
    }

    // MARK: Fighting

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.attack, by: number, world: &world)
        let count = (world.random.next() & 15) + 3 + 7
        world[number].monster.pauseEnd = world.level.time(after: Double(count) * LevelState.frameTime)
    }

    /// Lets an actor fire a bullet (`actorMachineGun`).
    ///
    /// - Parameters:
    ///   - number: The actor.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func fire(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let flash = MonsterWeapon.actorMachineGun.flashes[0]
        let muzzle = world.muzzle(flash, of: number, in: engine)
        var direction = muzzle.axes.forward
        if let enemy = engine.entity(world[number].enemy) {
            var target: SIMD3<Float>
            if world[enemy].health > 0 {
                target = engine[enemy].state.origin + -0.2 * world[enemy].velocity
                target.z += Float(world[enemy].viewHeight)
            } else {
                target = engine[enemy].absoluteBox.minimum
                target.z += engine[enemy].size.z / 2
            }
            direction = target - muzzle.start
            direction.normalize()
        }
        try world.fire(
            .bullet(damage: 3, knockback: 4), from: number, at: muzzle.start, along: direction, flash: flash,
            in: &engine)
    }

    // MARK: Being hurt

    static func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        world.showWounds(of: number, in: &engine)
        guard world.feelsPainNow(number) else { return }
        if let player = hit.attacker, world.isPlayer(player), Double(world.random.unitValue()) < 0.4 {
            world[number].idealYaw = (engine[player].state.origin - engine[number].state.origin).yaw
            begin(Double(world.random.unitValue()) < 0.5 ? .flipoff : .taunt, by: number, world: &world)
            let complaint = complaints[Int(world.random.next()) % complaints.count]
            engine.print("\(name(of: number)): \(complaint)!\n", to: player, level: .chat)
            return
        }
        let pains: [Move] = [.pain1, .pain2, .pain3]
        begin(pains[Int(world.random.next()) % pains.count], by: number, world: &world)
    }

    static func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        if world[number].health <= -80 {
            try world.tearApart(number, into: .flesh, damage: damage, attenuation: nil, in: &engine)
        } else if world.beginsToDie(number) {
            begin(world.random.next() % 2 == 0 ? .death1 : .death2, by: number, world: &world)
        }
    }
}
