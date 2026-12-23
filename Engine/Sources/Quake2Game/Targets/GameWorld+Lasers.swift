// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of target_laser in id's game/g_target.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The bit of a laser's ``GameEntity/spawnFlags`` that lets it spark once, because it was turned on or has moved.
    private static let laserSparks = Int32(bitPattern: 0x8000_0000)

    // MARK: Lasers

    /// Gets a laser ready, once everything else is there (`target_laser_start`).
    ///
    /// - Parameters:
    ///   - number: The laser.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func startLaser(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let flags = self[number].spawnFlags
        self[number].movement = .none
        engine[number].solidity = .none
        engine[number].state.renderFlags.formUnion([.beam, .translucent])
        // It is only drawn if it has a model.
        engine[number].state.model = .world
        engine[number].state.frame = flags & 64 != 0 ? 16 : 4
        let colors: [(bit: Int32, color: UInt32)] = [
            (2, 0xF2F2_F0F0), (4, 0xD0D1_D2D3), (8, 0xF3F3_F1F1), (16, 0xDCDD_DEDF), (32, 0xE0E1_E2E3),
        ]
        if let color = colors.first(where: { flags & $0.bit != 0 })?.color { engine[number].state.skin = color }
        if engine.entity(self[number].enemy) == nil { aimLaser(number, in: &engine) }
        self[number].use = .laser
        self[number].think = .laserFire
        if self[number].damage == 0 { self[number].damage = 1 }
        engine[number].box = BoundingBox(from: SIMD3(repeating: -8), to: SIMD3(repeating: 8))
        engine.link(number)
        if flags & 1 != 0 {
            try turnLaserOn(number, in: &engine)
        } else {
            turnLaserOff(number, in: &engine)
        }
    }

    /// Finds what a laser aims at, or in which direction it goes.
    ///
    /// - Parameters:
    ///   - number: The laser.
    ///   - engine: What the game can ask of the server.
    private mutating func aimLaser(_ number: EntityNumber, in engine: inout some GameEngine) {
        guard let target = self[number].keys.target else {
            self[number].moveDirection = engine[number].state.angles.moveDirection
            engine[number].state.angles = .zero
            return
        }
        guard let found = entity(named: target, after: nil, in: engine) else {
            let place = engine[number].state.origin.consoleText
            engine.log("\(self[number].className ?? "") at \(place): \(target) is a bad target\n")
            return
        }
        self[number].enemy = engine.reference(to: found)
    }

    /// Turns a laser on (`target_laser_on`).
    ///
    /// - Parameters:
    ///   - number: The laser.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func turnLaserOn(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if engine.entity(self[number].activator) == nil { self[number].activator = engine.reference(to: number) }
        self[number].spawnFlags |= Self.laserSparks | 1
        engine[number].flags.remove(.hidden)
        try fireLaser(number, in: &engine)
    }

    /// Turns a laser off (`target_laser_off`).
    ///
    /// - Parameters:
    ///   - number: The laser.
    ///   - engine: What the game can ask of the server.
    private mutating func turnLaserOff(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].spawnFlags &= ~1
        engine[number].flags.insert(.hidden)
        self[number].nextThink = 0
    }

    /// Turns a laser on or off (`target_laser_use`).
    ///
    /// - Parameters:
    ///   - number: The laser.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useLaser(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[number].activator = activator.map { engine.reference(to: $0) }
        if self[number].spawnFlags & 1 != 0 {
            turnLaserOff(number, in: &engine)
        } else {
            try turnLaserOn(number, in: &engine)
        }
    }

    /// Hurts everyone in a laser's way until it meets something else (`target_laser_think`).
    ///
    /// - Parameters:
    ///   - number: The laser.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func fireLaser(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let count: UInt8 = self[number].spawnFlags & Self.laserSparks != 0 ? 8 : 4
        followLaserTarget(of: number, in: engine)
        var start = engine[number].state.origin
        let end = start + 2048 * self[number].moveDirection
        var passed = number
        // Two entities in the same place would else be hit in turn for ever, as in id's code.
        for _ in 0..<engine.entityCount {
            let query = TraceQuery(from: start, to: end, box: .point, mask: [.solid, .monster, .deadMonster])
            let hit = engine.trace(query, passing: passed)
            let other = hit.entity ?? .world
            start = hit.trace.end
            if self[other].vulnerability != .none, !self[other].flags.contains(.ignoresLasers) {
                try burn(other, with: number, at: start, in: &engine)
            }
            guard engine[other].flags.contains(.monster) || isPlayer(other) else {
                if self[number].spawnFlags & Self.laserSparks != 0 {
                    self[number].spawnFlags &= ~Self.laserSparks
                    showLaserSparks(of: number, count: count, at: hit.trace, in: &engine)
                }
                break
            }
            passed = other
        }
        engine[number].state.oldOrigin = start
        self[number].nextThink = level.time(after: LevelState.frameTime)
    }

    /// Aims a laser at the middle of its target, which may move.
    ///
    /// - Parameters:
    ///   - number: The laser.
    ///   - engine: What the game can ask of the server.
    private mutating func followLaserTarget(of number: EntityNumber, in engine: borrowing some GameEngine) {
        guard let target = engine.entity(self[number].enemy) else { return }
        let old = self[number].moveDirection
        let middle = engine[target].absoluteBox.minimum + 0.5 * engine[target].size
        self[number].moveDirection = middle - engine[number].state.origin
        self[number].moveDirection.normalize()
        if self[number].moveDirection != old { self[number].spawnFlags |= Self.laserSparks }
    }

    /// Hurts what is in a laser's way.
    ///
    /// - Parameters:
    ///   - other: What is in its way.
    ///   - number: The laser.
    ///   - point: Where it is hit.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func burn(
        _ other: EntityNumber, with number: EntityNumber, at point: SIMD3<Float>, in engine: inout some GameEngine
    ) throws(EngineError) {
        var hit = Hit(
            from: number, at: point, along: self[number].moveDirection, damage: self[number].damage, knockback: 1,
            options: .isEnergy, cause: .laser)
        hit.attacker = engine.entity(self[number].activator)
        // T_Damage brings the laser's own direction to the length 1 again, which can change its last bits.
        self[number].moveDirection.normalize()
        try hurt(other, by: hit, in: &engine)
    }

    /// Lets a laser spark where it meets a wall.
    ///
    /// - Parameters:
    ///   - number: The laser.
    ///   - count: How many sparks there are.
    ///   - trace: How it met the wall.
    ///   - engine: What the game can ask of the server.
    private func showLaserSparks(
        of number: EntityNumber, count: UInt8, at trace: TraceResult, in engine: inout some GameEngine
    ) {
        var effect = TemporaryEntity(.laserSparks)
        effect.count = count
        effect.position = trace.end
        effect.direction = trace.normal
        effect.color = UInt8(truncatingIfNeeded: engine[number].state.skin)
        engine.send(.temporaryEntity(effect), to: .withinSight(of: trace.end), isReliable: false)
    }
}
