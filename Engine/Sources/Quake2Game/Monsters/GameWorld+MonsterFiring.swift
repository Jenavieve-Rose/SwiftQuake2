// SPDX-License-Identifier: GPL-2.0-or-later
// The monster_fire_ functions of id's game/g_monster.c, and G_ProjectSource with monster_flash_offset as they use it.
public import Quake2Foundation
public import Quake2Networking

/// What a monster fires, and how hard it hits (the arguments of the `monster_fire_` functions).
///
/// ```swift
/// try world.fire(.rocket(damage: 50, speed: 500), from: number, at: start, along: aim, flash: flash, in: &engine)
/// ```
public enum MonsterShot: Sendable {
    /// A bullet, which can stray to the side and up (`monster_fire_bullet`).
    case bullet(damage: Int32, knockback: Int32, spread: SIMD2<Int32> = SIMD2(300, 500))

    /// Pellets of a shotgun (`monster_fire_shotgun`).
    case pellets(damage: Int32, knockback: Int32, spread: SIMD2<Int32> = SIMD2(1000, 500), count: Int = 12)

    /// A blaster's bolt (`monster_fire_blaster`).
    case bolt(damage: Int32, speed: Int32, effects: EntityEffects)

    /// A grenade, which goes off after two and a half seconds (`monster_fire_grenade`).
    case grenade(damage: Int32, speed: Int32)

    /// A rocket (`monster_fire_rocket`).
    case rocket(damage: Int32, speed: Int32)

    /// The shot of a railgun (`monster_fire_railgun`).
    case rail(damage: Int32, knockback: Int32)

    /// The ball of a BFG10K (`monster_fire_bfg`).
    case bfg(damage: Int32, speed: Int32, radius: Float)
}

extension GameWorld {
    /// Lets a monster fire, and shows the flash (the `monster_fire_` functions).
    ///
    /// - Parameters:
    ///   - shot: What it fires.
    ///   - number: The monster.
    ///   - start: Where the shot begins.
    ///   - direction: Where it is aimed.
    ///   - flash: The place on the monster that flashes.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func fire(
        _ shot: MonsterShot, from number: EntityNumber, at start: SIMD3<Float>, along direction: SIMD3<Float>,
        flash: MonsterFlash, in engine: inout some GameEngine
    ) throws(EngineError) {
        var direction = direction
        switch shot {
        case .bullet(let damage, let knockback, let spread):
            let bullet = Bullet(damage: damage, knockback: knockback, spread: spread, cause: .unknown)
            try fire(bullet, from: number, at: start, along: &direction, in: &engine)
        case .pellets(let damage, let knockback, let spread, let count):
            let pellet = Bullet(
                damage: damage, knockback: knockback, spread: spread, impact: .shotgun, cause: .unknown)
            for _ in 0..<count { try fire(pellet, from: number, at: start, along: &direction, in: &engine) }
        case .bolt(let damage, let speed, let effects):
            direction.normalize()
            try fireBolt(
                from: number, at: start, along: direction, damage: damage, speed: speed, effects: effects,
                cause: .blaster, in: &engine)
        case .grenade(let damage, let speed):
            let grenade = Grenade(damage: damage, radius: Float(damage + 40), speed: speed, timer: 2.5)
            try fire(grenade, from: number, at: start, along: direction, in: &engine)
        case .rocket(let damage, let speed):
            try fireRocket(
                from: number, at: start, along: direction, damage: damage, speed: speed, radius: Float(damage + 20),
                radiusDamage: damage, in: &engine)
        case .rail(let damage, let knockback):
            try fireRail(
                from: number, at: start, along: direction, damage: damage, knockback: knockback, in: &engine)
        case .bfg(let damage, let speed, let radius):
            try fireBFG(
                from: number, at: start, along: direction, damage: damage, speed: speed, radius: radius, in: &engine)
        }
        let message = MonsterFlashMessage(entity: number, number: flash)
        engine.send(.monsterFlash(message), to: .withinSight(of: start), isReliable: false)
    }

    /// Returns where the muzzle of a monster's weapon is (`G_ProjectSource` with `monster_flash_offset`).
    ///
    /// - Parameters:
    ///   - flash: The place on the monster that flashes.
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The muzzle, and the directions in which the monster looks.
    public func muzzle(
        _ flash: MonsterFlash, of number: EntityNumber, in engine: borrowing some GameEngine
    ) -> (start: SIMD3<Float>, axes: AngleAxes) {
        let axes = AngleAxes(angles: engine[number].state.angles)
        return (engine[number].state.origin.projected(by: flash.offset, along: axes), axes)
    }

    /// Returns where the eyes of an entity are.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The place, `viewheight` above the origin.
    public func eyes(of number: EntityNumber, in engine: borrowing some GameEngine) -> SIMD3<Float> {
        var place = engine[number].state.origin
        place.z += Float(self[number].viewHeight)
        return place
    }
}
