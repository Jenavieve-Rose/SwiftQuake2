// SPDX-License-Identifier: GPL-2.0-or-later
// VelocityForDamage, ClipGibVelocity, ThrowGib, ThrowHead, ThrowDebris, the functions of gibs, and BecomeExplosion1 and
// BecomeExplosion2 of id's game/g_misc.c.
import Foundation
import Quake2Foundation
import Quake2Networking

/// Whether a thrown piece is of flesh or of metal (`GIB_`).
public enum GibKind: Sendable {
    /// It falls and lies still (`GIB_ORGANIC`).
    case organic

    /// It bounces (`GIB_METALLIC`).
    case metallic
}

extension GameWorld {
    /// Shows an explosion where an entity is, and removes the entity (`BecomeExplosion1` and `BecomeExplosion2`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: How the explosion looks.
    ///   - engine: What the game can ask of the server.
    public mutating func replaceWithExplosion(
        _ number: EntityNumber, _ kind: TemporaryEntity.Kind = .explosion1, in engine: inout some GameEngine
    ) {
        let origin = engine[number].state.origin
        var effect = TemporaryEntity(kind)
        effect.position = origin
        engine.send(.temporaryEntity(effect), to: .withinSight(of: origin), isReliable: false)
        free(number, in: &engine)
    }

    // MARK: Chance

    /// Returns a point somewhere in a box.
    ///
    /// - Parameters:
    ///   - center: The middle of the box.
    ///   - size: How far the box reaches from its middle in each direction.
    /// - Returns: The point.
    mutating func randomPoint(around center: SIMD3<Float>, within size: SIMD3<Float>) -> SIMD3<Float> {
        var point = center
        for axis in 0..<3 {
            point[axis] = Float(Double(center[axis]) + random.signedValue() * Double(size[axis]))
        }
        return point
    }

    /// Returns how fast something turns that is thrown.
    ///
    /// - Parameter limit: The highest speed.
    /// - Returns: A speed for each angle.
    mutating func randomTurn(upTo limit: Float) -> SIMD3<Float> {
        var turn = SIMD3<Float>.zero
        for axis in 0..<3 { turn[axis] = random.unitValue() * limit }
        return turn
    }

    /// Returns how fast a piece flies away after a hit (`VelocityForDamage`).
    ///
    /// - Parameter damage: How hard the hit was.
    /// - Returns: The velocity.
    private mutating func gibVelocity(for damage: Int32) -> SIMD3<Float> {
        let x = Float(100 * random.signedValue())
        let y = Float(100 * random.signedValue())
        let z = Float(200 + 100 * Double(random.unitValue()))
        return SIMD3(x, y, z) * (damage < 50 ? 0.7 : 1.2)
    }

    /// Returns a velocity that isn't too high, and always goes up a little (`ClipGibVelocity`).
    ///
    /// - Parameter velocity: The velocity.
    /// - Returns: The velocity within its limits.
    private static func limitedGibVelocity(_ velocity: SIMD3<Float>) -> SIMD3<Float> {
        SIMD3(
            min(max(velocity.x, -300), 300), min(max(velocity.y, -300), 300), min(max(velocity.z, 200), 500))
    }

    // MARK: Throwing

    /// Lets an entity become a piece that falls or bounces and later goes away.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: Of what it is.
    ///   - velocity: How fast the thing moved from which it comes.
    ///   - damage: How hard the hit was.
    private mutating func prepareGib(
        _ number: EntityNumber, _ kind: GibKind, from velocity: SIMD3<Float>, damage: Int32
    ) {
        self[number].flags.insert(.ignoresKnockback)
        self[number].vulnerability = .hurt
        self[number].death = .free
        self[number].movement = kind == .organic ? .toss : .bounce
        if kind == .organic { self[number].touch = .gib }
        let scale: Float = kind == .organic ? 0.5 : 1
        let throwVelocity = gibVelocity(for: damage)
        self[number].velocity = Self.limitedGibVelocity(velocity + scale * throwVelocity)
    }

    /// Lets a piece go away after 10 to 20 seconds.
    ///
    /// - Parameter number: The piece.
    private mutating func removeGibLater(_ number: EntityNumber) {
        self[number].think = .free
        self[number].nextThink = level.time + 10 + random.unitValue() * 10
    }

    /// Throws a piece out of an entity (`ThrowGib`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - model: The model of the piece.
    ///   - damage: How hard the hit was.
    ///   - kind: Of what it is.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    public mutating func throwGib(
        from number: EntityNumber, _ model: String, damage: Int32, _ kind: GibKind,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        let gib = try spawn(in: &engine)
        let size = 0.5 * engine[number].size
        engine[gib].state.origin = randomPoint(around: engine[number].absoluteBox.minimum + size, within: size)
        engine.setModel(model, of: gib)
        engine[gib].solidity = .none
        engine[gib].state.effects.insert(.gib)
        prepareGib(gib, kind, from: self[number].velocity, damage: damage)
        self[gib].angularVelocity = randomTurn(upTo: 600)
        removeGibLater(gib)
        engine.link(gib)
    }

    /// Lets an entity itself become a thrown head (`ThrowHead`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - model: The model of the head.
    ///   - damage: How hard the hit was.
    ///   - kind: Of what it is.
    ///   - engine: What the game can ask of the server.
    public mutating func throwHead(
        of number: EntityNumber, _ model: String, damage: Int32, _ kind: GibKind, in engine: inout some GameEngine
    ) {
        engine[number].state.skin = 0
        engine[number].state.frame = 0
        engine[number].box = .point
        engine[number].state.model2 = .none
        engine.setModel(model, of: number)
        engine[number].solidity = .none
        engine[number].state.effects.insert(.gib)
        engine[number].state.effects.remove(.flies)
        engine[number].state.sound = .none
        engine[number].flags.remove(.monster)
        prepareGib(number, kind, from: self[number].velocity, damage: damage)
        self[number].angularVelocity.y = Float(random.signedValue() * 600)
        removeGibLater(number)
        engine.link(number)
    }

    /// Throws a piece of something that breaks (`ThrowDebris`).
    ///
    /// - Parameters:
    ///   - number: What breaks.
    ///   - model: The model of the piece.
    ///   - speed: How fast it flies.
    ///   - origin: Where it begins.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    public mutating func throwDebris(
        from number: EntityNumber, _ model: String, speed: Float, at origin: SIMD3<Float>,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        let chunk = try spawn(in: &engine)
        engine[chunk].state.origin = origin
        engine.setModel(model, of: chunk)
        let x = Float(100 * random.signedValue())
        let y = Float(100 * random.signedValue())
        let z = Float(100 + 100 * random.signedValue())
        self[chunk].velocity = self[number].velocity + speed * SIMD3(x, y, z)
        self[chunk].movement = .bounce
        engine[chunk].solidity = .none
        self[chunk].angularVelocity = randomTurn(upTo: 600)
        self[chunk].think = .free
        self[chunk].nextThink = level.time + 5 + random.unitValue() * 5
        self[chunk].className = "debris"
        self[chunk].vulnerability = .hurt
        self[chunk].death = .free
        engine.link(chunk)
    }

    // MARK: Pieces on the ground

    /// Lets a piece of flesh that met the ground lie flat on it (`gib_touch`).
    ///
    /// - Parameters:
    ///   - number: The piece.
    ///   - contact: Where it met something, or `nil`.
    ///   - engine: What the game can ask of the server.
    mutating func touchGib(_ number: EntityNumber, contact: Contact?, in engine: inout some GameEngine) {
        guard engine.entity(self[number].ground) != nil else { return }
        self[number].touch = nil
        guard let contact else { return }
        engine.play("misc/fhit3.wav", of: number, on: .voice)
        engine[number].state.angles = AngleAxes(angles: contact.normal.directionAngles).right.directionAngles
        if engine[number].state.model == smallMeatModel {
            engine[number].state.frame &+= 1
            planNextFrame(.gibSettle, for: number)
        }
    }

    /// Shows the next picture of a small piece that spreads on the ground (`gib_think`).
    ///
    /// - Parameters:
    ///   - number: The piece.
    ///   - engine: What the game can ask of the server.
    mutating func settleGib(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].state.frame &+= 1
        self[number].nextThink = level.time(after: LevelState.frameTime)
        if engine[number].state.frame == 10 {
            self[number].think = .free
            self[number].nextThink = level.time + 8 + random.unitValue() * 10
        }
    }
}
