// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_mutant.c.
import Quake2Foundation
import Quake2Networking

extension Mutant {
    // MARK: Deciding to attack

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        begin(.jump, by: number, world: &world)
    }

    static func decideAttack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        guard let enemy = engine.entity(world[number].enemy), world[enemy].health > 0 else { return false }
        if world.distanceClass(from: number, to: enemy, in: engine) == .melee {
            world[number].monster.attackStyle = .melee
            return true
        }
        guard wantsToLeap(number, at: enemy, world: &world, engine: engine) else { return false }
        world[number].monster.attackStyle = .missile
        return true
    }

    /// Returns whether a mutant leaps at its enemy (`mutant_check_jump`).
    ///
    /// - Parameters:
    ///   - number: The mutant.
    ///   - enemy: Its enemy.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the enemy is about as high as the mutant, far enough away, and chance allows it.
    private static func wantsToLeap(
        _ number: EntityNumber, at enemy: EntityNumber, world: inout GameWorld, engine: borrowing some GameEngine
    ) -> Bool {
        let bottom = Double(engine[enemy].absoluteBox.minimum.z)
        let height = Double(engine[enemy].size.z)
        guard Double(engine[number].absoluteBox.minimum.z) <= bottom + 0.75 * height,
            Double(engine[number].absoluteBox.maximum.z) >= bottom + 0.25 * height
        else { return false }
        var way = engine[number].state.origin - engine[enemy].state.origin
        way.z = 0
        let distance = way.length
        guard distance >= 100 else { return false }
        return distance <= 100 || Double(world.random.unitValue()) >= 0.9
    }

    // MARK: Leaping

    /// Throws the mutant forward and up (`mutant_jump_takeoff`).
    ///
    /// - Parameters:
    ///   - number: The mutant.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func takeOff(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        engine.play(Sound.sight, of: number, on: .voice)
        let forward = AngleAxes(angles: engine[number].state.angles).forward
        engine[number].state.origin.z += 1
        world[number].velocity = forward * 600
        world[number].velocity.z = 250
        world[number].ground = nil
        world[number].monster.flags.insert(.isDucking)
        world[number].monster.nextAttack = world.level.time + 3
        world[number].touch = .mutantJump
    }

    /// Lets a mutant land, or go on flying (`mutant_check_landing`).
    ///
    /// - Parameters:
    ///   - number: The mutant.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func checkLanding(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        if world[number].ground != nil {
            engine.play(Sound.thud, of: number, on: .weapon)
            world[number].monster.nextAttack = 0
            world[number].monster.flags.remove(.isDucking)
            return
        }
        let isOverdue = world.level.time > world[number].monster.nextAttack
        world[number].monster.nextFrame = isOverdue ? Picture.attack02 : Picture.attack05
    }

    /// Lets a leaping mutant hurt what it flies into, and ends the leap on the ground (`mutant_jump_touch`).
    ///
    /// - Parameters:
    ///   - number: The mutant.
    ///   - other: What it touches.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func land(
        _ number: EntityNumber, on other: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard world[number].health > 0 else {
            world[number].touch = nil
            return
        }
        if world[other].vulnerability != .none, world[number].velocity.length > 400 {
            try ram(other, with: number, world: &world, engine: &engine)
        }
        if !world.standsFirmly(number, in: &engine) {
            if world[number].ground != nil {
                world[number].monster.nextFrame = Picture.attack02
                world[number].touch = nil
            }
            return
        }
        world[number].touch = nil
    }

    /// Hurts what a fast leaping mutant flies into (the damage in `mutant_jump_touch`).
    ///
    /// - Parameters:
    ///   - other: What it flies into.
    ///   - number: The mutant.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private static func ram(
        _ other: EntityNumber, with number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let velocity = world[number].velocity
        var normal = velocity
        normal.normalize()
        let point = engine[number].state.origin + engine[number].box.maximum.x * normal
        let damage = Int32(truncatingLikeX86: Double(40 + 10 * world.random.unitValue()))
        // id hands `T_Damage` the velocity itself as the direction, which it cuts to the length 1.
        world[number].velocity = normal
        let blow = Hit(
            from: number, at: point, along: velocity, normal: normal, damage: damage, knockback: damage,
            cause: .unknown)
        try world.hurt(other, by: blow, in: &engine)
    }
}
