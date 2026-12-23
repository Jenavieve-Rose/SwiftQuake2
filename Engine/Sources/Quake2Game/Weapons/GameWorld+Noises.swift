// SPDX-License-Identifier: GPL-2.0-or-later
// PlayerNoise of id's game/p_weapon.c.
import Quake2Foundation
public import Quake2Networking

/// What made a noise that monsters can hear (`PNOISE_`).
///
/// ```swift
/// try world.makeNoise(.player, by: player, at: engine[player].state.origin, in: &engine)
/// ```
public enum NoiseKind: Sendable {
    /// The player, by jumping, falling or being hurt (`PNOISE_SELF`).
    case player

    /// The player's weapon, unless it has a silencer (`PNOISE_WEAPON`).
    case weapon

    /// A shot that hit something (`PNOISE_IMPACT`).
    case impact
}

extension GameWorld {
    /// Notes a noise, so that monsters that don't see the player can come to where it was (`PlayerNoise`).
    ///
    /// Each player has two invisible entities that mark the last noises: one for the player and the weapon, and one
    /// for the shots.
    ///
    /// - Parameters:
    ///   - kind: What made it.
    ///   - number: The player. Nothing happens for anyone else.
    ///   - place: Where it was.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    public mutating func makeNoise(
        _ kind: NoiseKind, by number: EntityNumber, at place: SIMD3<Float>, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let shots = self[player: number]?.weaponry.silencedShots else { return }
        if kind == .weapon, shots != 0 {
            self[player: number]?.weaponry.silencedShots -= 1
            return
        }
        guard !engine.isDeathmatch, !self[number].flags.contains(.noTarget) else { return }
        if engine.entity(self[number].noiseMark) == nil {
            self[number].noiseMark = try spawnNoiseMark(of: number, in: &engine)
            self[number].impactMark = try spawnNoiseMark(of: number, in: &engine)
        }
        let source = kind == .impact ? self[number].impactMark : self[number].noiseMark
        guard let source, let mark = engine.entity(source) else { return }
        let noise = HeardNoise(source: source, frame: level.frameNumber)
        if kind == .impact { level.impactNoise = noise } else { level.noise = noise }
        engine[mark].state.origin = place
        let reach = engine[mark].box.maximum
        engine[mark].absoluteBox = BoundingBox(from: place - reach, to: place + reach)
        self[mark].teleportTime = level.time
        engine.link(mark)
    }

    /// Makes an invisible entity that marks a noise.
    ///
    /// - Parameters:
    ///   - number: The player who makes the noises.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The entity.
    /// - Throws: `EngineError.drop` if the game is full.
    private mutating func spawnNoiseMark(
        of number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> EntityReference {
        let mark = try spawn(in: &engine)
        self[mark].className = "player_noise"
        engine[mark].box = BoundingBox(from: SIMD3(repeating: -8), to: SIMD3(repeating: 8))
        engine[mark].owner = engine.reference(to: number)
        engine[mark].flags = .hidden
        return engine.reference(to: mark)
    }
}
