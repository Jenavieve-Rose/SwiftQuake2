// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of id's game/m_soldier.c with which the guards fight.
import Quake2Foundation
import Quake2Networking

extension Soldier {
    static func greet(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let isFirst = Double(world.random.unitValue()) < 0.5
        engine.play(isFirst ? "soldier/solsght1.wav" : "soldier/solsrch1.wav", of: number, on: .voice)
        guard engine.value(of: "skill") > 0, let enemy = engine.entity(world[number].enemy),
            world.distanceClass(from: number, to: enemy, in: engine) >= .middle,
            Double(world.random.unitValue()) > 0.5
        else { return }
        begin(.attack6, by: number, world: &world)
    }

    static func attack(
        _ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        guard engine[number].state.skin < 4 else { return begin(.attack4, by: number, world: &world) }
        begin(Double(world.random.unitValue()) < 0.5 ? .attack1 : .attack2, by: number, world: &world)
    }

    static func dodge(
        _ number: EntityNumber, shotOf attacker: EntityNumber, after time: Float, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {
        guard Double(world.random.unitValue()) <= 0.25 else { return }
        if engine.entity(world[number].enemy) == nil { world[number].enemy = engine.reference(to: attacker) }
        let skill = engine.value(of: "skill")
        if skill == 0 { return begin(.duck, by: number, world: &world) }
        world[number].monster.pauseEnd = Float(Double(world.level.time + time) + 0.3)
        let choice = Double(world.random.unitValue())
        let ducks = skill == 1 ? choice > 0.33 : skill >= 2 && choice > 0.66
        begin(ducks ? .duck : .attack3, by: number, world: &world)
    }

    // MARK: Shooting

    /// Fires the guard's weapon (`soldier_fire`).
    ///
    /// - Parameters:
    ///   - shot: Which of the eight shots of id's animations it is. The sixth and seventh are fired as he falls.
    ///   - number: The guard.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    static func fire(
        _ shot: Int, by number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) {
        let isFalling = shot == 5 || shot == 6
        let enemy = engine.entity(world[number].enemy)
        guard enemy != nil || isFalling else {
            world[number].monster.flags.remove(.holdsFrame)
            return
        }
        let skin = engine[number].state.skin
        let weapon: MonsterWeapon =
            skin < 2 ? .soldierBlaster : skin < 4 ? .soldierShotgun : .soldierMachineGun
        let flash = weapon.flashes[shot]
        let muzzle = world.muzzle(flash, of: number, in: engine)
        var direction = muzzle.axes.forward
        if !isFalling, let enemy {
            direction = scattered(from: muzzle.start, at: enemy, world: &world, engine: engine)
        }
        if skin <= 1 {
            try world.fire(
                .bolt(damage: 5, speed: 600, effects: .blaster), from: number, at: muzzle.start, along: direction,
                flash: flash, in: &engine)
        } else if skin <= 3 {
            try world.fire(
                .pellets(damage: 2, knockback: 1), from: number, at: muzzle.start, along: direction, flash: flash,
                in: &engine)
        } else {
            if !world[number].monster.flags.contains(.holdsFrame) {
                let count = 3 + world.random.next() % 8
                world[number].monster.pauseEnd = world.level.time(after: Double(count) * LevelState.frameTime)
            }
            try world.fire(
                .bullet(damage: 2, knockback: 4), from: number, at: muzzle.start, along: direction, flash: flash,
                in: &engine)
            world.holdUntilPauseEnds(number)
        }
    }

    /// Returns the direction of a shot at the enemy that strays by chance.
    ///
    /// - Parameters:
    ///   - start: Where the shot begins.
    ///   - enemy: The enemy.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The direction, of length 1.
    private static func scattered(
        from start: SIMD3<Float>, at enemy: EntityNumber, world: inout GameWorld,
        engine: borrowing some GameEngine
    ) -> SIMD3<Float> {
        let aim = world.eyes(of: enemy, in: engine) - start
        let axes = AngleAxes(angles: aim.directionAngles)
        let side = Float(world.random.signedValue() * 1000)
        let height = Float(world.random.signedValue() * 500)
        var end = start + 8192 * axes.forward
        end += side * axes.right
        end += height * axes.up
        var direction = end - start
        direction.normalize()
        return direction
    }

    // MARK: Going on

    /// Returns whether a guard with a living enemy goes on at once: in the hardest game by chance, and always
    /// within reach.
    ///
    /// - Parameters:
    ///   - number: The guard.
    ///   - enemy: The enemy.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if he does.
    private static func presses(
        _ number: EntityNumber, on enemy: EntityNumber, world: inout GameWorld, engine: inout some GameEngine
    ) -> Bool {
        (engine.value(of: "skill") == 3 && Double(world.random.unitValue()) < 0.5)
            || world.distanceClass(from: number, to: enemy, in: engine) == .melee
    }

    /// Lets a guard with a blaster shoot again, or finish (`soldier_attack1_refire1`, `soldier_attack2_refire1`).
    ///
    /// - Parameters:
    ///   - number: The guard.
    ///   - again: The picture from which he shoots again.
    ///   - end: The picture with which he finishes.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func refireSlowly(
        _ number: EntityNumber, to again: UInt16, else end: UInt16, _ world: inout GameWorld,
        _ engine: inout some GameEngine
    ) {
        guard engine[number].state.skin <= 1, let enemy = engine.entity(world[number].enemy), world[enemy].health > 0
        else { return }
        let goesOn = presses(number, on: enemy, world: &world, engine: &engine)
        world[number].monster.nextFrame = goesOn ? again : end
    }

    /// Lets a guard with a shotgun or a machine gun shoot again (`soldier_attack1_refire2`,
    /// `soldier_attack2_refire2`).
    ///
    /// - Parameters:
    ///   - number: The guard.
    ///   - again: The picture from which he shoots again.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func refireQuickly(
        _ number: EntityNumber, to again: UInt16, _ world: inout GameWorld, _ engine: inout some GameEngine
    ) {
        guard engine[number].state.skin >= 2, let enemy = engine.entity(world[number].enemy), world[enemy].health > 0
        else { return }
        if presses(number, on: enemy, world: &world, engine: &engine) { world[number].monster.nextFrame = again }
    }

    /// Lets a ducked guard shoot again while there is time (`soldier_attack3_refire`).
    ///
    /// - Parameters:
    ///   - number: The guard.
    ///   - world: The game's state.
    static func stayDown(_ number: EntityNumber, world: inout GameWorld) {
        guard Double(world.level.time) + 0.4 < Double(world[number].monster.pauseEnd) else { return }
        world[number].monster.nextFrame = Picture.attak303
    }

    /// Lets a running guard shoot again, in the hardest game and far from the enemy (`soldier_attack6_refire`).
    ///
    /// - Parameters:
    ///   - number: The guard.
    ///   - world: The game's state.
    ///   - engine: What the game can ask of the server.
    static func runOn(_ number: EntityNumber, world: inout GameWorld, engine: inout some GameEngine) {
        guard let enemy = engine.entity(world[number].enemy), world[enemy].health > 0,
            world.distanceClass(from: number, to: enemy, in: engine) >= .middle, engine.value(of: "skill") == 3
        else { return }
        world[number].monster.nextFrame = Picture.runs03
    }
}
