// SPDX-License-Identifier: GPL-2.0-or-later
// fire_grenade, fire_grenade2, Grenade_Touch and Grenade_Explode of id's game/g_weapon.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// A grenade that is about to fly (the arguments of `fire_grenade` and `fire_grenade2`).
///
/// ```swift
/// let grenade = Grenade(damage: 120, radius: 160, speed: 600, timer: 2.5)
/// try world.fire(grenade, from: player, at: muzzle, along: forward, in: &engine)
/// ```
struct Grenade {
    /// Where a grenade comes from, by which its looks and the message about a death differ.
    enum Origin {
        /// The grenade launcher or a monster.
        case launcher

        /// A player's hand.
        case hand

        /// A player's hand, in which it went off because it was held for too long.
        case heldTooLong
    }

    /// How much it hurts in its middle.
    var damage: Int32

    /// How far it reaches.
    var radius: Float

    /// How fast it flies.
    var speed: Int32

    /// After how many seconds it goes off by itself.
    var timer: Float

    /// Where it comes from.
    var origin = Origin.launcher
}

extension GameWorld {
    /// The meaning of a grenade's ``GameEntity/spawnFlags``.
    private enum GrenadeFlags {
        /// It was thrown by hand.
        static let isThrown: Int32 = 1

        /// It went off in the hand.
        static let isHeld: Int32 = 2
    }

    /// Fires or throws a grenade (`fire_grenade` and `fire_grenade2`).
    ///
    /// - Parameters:
    ///   - grenade: The grenade.
    ///   - number: Who fires or throws it.
    ///   - start: Where it begins.
    ///   - direction: Where it is aimed.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fire(
        _ grenade: Grenade, from number: EntityNumber, at start: SIMD3<Float>, along direction: SIMD3<Float>,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        let isFromHand = grenade.origin != .launcher
        let axes = AngleAxes(angles: direction.directionAngles)
        let shot = try spawn(in: &engine)
        engine[shot].state.origin = start
        let up = Float(200 + random.signedValue() * 10)
        let right = Float(random.signedValue() * 10)
        self[shot].velocity = Float(grenade.speed) * direction + up * axes.up + right * axes.right
        self[shot].angularVelocity = SIMD3(repeating: 300)
        prepareShot(shot, of: number, .bounce, in: &engine)
        engine[shot].state.effects.insert(.grenade)
        let model = isFromHand ? "models/objects/grenade2/tris.md2" : "models/objects/grenade/tris.md2"
        engine[shot].state.model = engine.modelIndex(named: model)
        self[shot].touch = .grenade
        self[shot].nextThink = level.time + grenade.timer
        self[shot].think = .grenadeExplode
        self[shot].damage = grenade.damage
        self[shot].damageRadius = grenade.radius
        self[shot].className = isFromHand ? "hgrenade" : "grenade"
        guard isFromHand else {
            engine.link(shot)
            return
        }
        self[shot].spawnFlags =
            grenade.origin == .heldTooLong ? GrenadeFlags.isThrown | GrenadeFlags.isHeld : GrenadeFlags.isThrown
        engine[shot].state.sound = engine.soundIndex(named: "weapons/hgrenc1b.wav")
        if grenade.timer <= 0 {
            try explodeGrenade(shot, in: &engine)
        } else {
            engine.play("weapons/hgrent1a.wav", of: number, on: .weapon)
            engine.link(shot)
        }
    }

    /// Gives a new shot what all shots that fly have in common.
    ///
    /// - Parameters:
    ///   - shot: The shot.
    ///   - number: Who fires it.
    ///   - movement: How it moves.
    ///   - engine: What the game can ask of the server.
    mutating func prepareShot(
        _ shot: EntityNumber, of number: EntityNumber, _ movement: MovementKind, in engine: inout some GameEngine
    ) {
        self[shot].movement = movement
        engine[shot].clipMask = .shotMask
        engine[shot].solidity = .box
        engine[shot].box = .point
        engine[shot].owner = engine.reference(to: number)
    }

    /// Lets a grenade bounce off a wall, or go off at something that can be hurt (`Grenade_Touch`).
    ///
    /// - Parameters:
    ///   - number: The grenade.
    ///   - other: What it meets.
    ///   - contact: Where it meets it, or `nil`.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touchGrenade(
        _ number: EntityNumber, by other: EntityNumber, contact: Contact?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard other != engine.entity(engine[number].owner) else { return }
        if contact?.surface.flags.contains(.sky) == true {
            free(number, in: &engine)
            return
        }
        guard self[other].vulnerability == .none else {
            self[number].enemy = engine.reference(to: other)
            try explodeGrenade(number, in: &engine)
            return
        }
        var sound = "weapons/grenlb1b.wav"
        if self[number].spawnFlags & GrenadeFlags.isThrown != 0 {
            sound = random.unitValue() > 0.5 ? "weapons/hgrenb1a.wav" : "weapons/hgrenb2a.wav"
        }
        engine.play(sound, of: number, on: .voice)
    }

    /// Lets a grenade go off (`Grenade_Explode`).
    ///
    /// - Parameters:
    ///   - number: The grenade.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func explodeGrenade(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let owner = engine.entity(engine[number].owner)
        let flags = self[number].spawnFlags
        let isThrown = flags & GrenadeFlags.isThrown != 0
        if let owner { try makeNoise(.impact, by: owner, at: engine[number].state.origin, in: &engine) }
        let enemy = engine.entity(self[number].enemy)
        if let enemy {
            let origin = engine[number].state.origin
            let box = engine[enemy].box
            let place = engine[enemy].state.origin
            let away = origin - (place + 0.5 * (box.minimum + box.maximum))
            let points = Float(Double(self[number].damage) - 0.5 * Double(away.length))
            let amount = Int32(truncatingLikeX86: Double(points))
            var hit = Hit(
                from: number, at: origin, along: place - origin, damage: amount, knockback: amount,
                options: .isIndirect, cause: isThrown ? .handGrenade : .grenade)
            hit.attacker = owner
            try hurt(enemy, by: hit, in: &engine)
        }
        let isHeld = flags & GrenadeFlags.isHeld != 0
        try explode(
            number, attacker: owner, damage: Float(self[number].damage), ignoring: enemy,
            radius: self[number].damageRadius,
            cause: isHeld ? .heldGrenade : isThrown ? .handGrenadeSplash : .grenadeSplash, in: &engine)
        let origin = engine[number].state.origin
        let isOnGround = engine.entity(self[number].ground) != nil
        let kind: TemporaryEntity.Kind =
            switch (self[number].liquidDepth != 0, isOnGround) {
            case (true, true): .grenadeExplosionInWater
            case (true, false): .rocketExplosionInWater
            case (false, true): .grenadeExplosion
            case (false, false): .rocketExplosion
            }
        showExplosion(kind, at: origin + -0.02 * self[number].velocity, heardFrom: origin, in: &engine)
        free(number, in: &engine)
    }

    /// Shows an explosion to all who can hear it.
    ///
    /// - Parameters:
    ///   - kind: What it looks like.
    ///   - place: Where it is shown.
    ///   - origin: From where it is heard, which isn't inside of a wall.
    ///   - engine: What the game can ask of the server.
    func showExplosion(
        _ kind: TemporaryEntity.Kind, at place: SIMD3<Float>, heardFrom origin: SIMD3<Float>,
        in engine: inout some GameEngine
    ) {
        var effect = TemporaryEntity(kind)
        effect.position = place
        engine.send(.temporaryEntity(effect), to: .withinHearing(of: origin), isReliable: false)
    }
}
