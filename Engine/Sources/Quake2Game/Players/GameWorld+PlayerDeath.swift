// SPDX-License-Identifier: GPL-2.0-or-later
// player_die, LookAtKiller, TossClientWeapon, body_die and CopyToBodyQue of id's game/p_client.c, and ThrowClientHead
// of g_misc.c.
import Foundation
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// A body whose health is lower than this falls to pieces.
    private static let gibLimit: Int32 = -40

    /// How far to each side the weapon and the quadruple damage fly, in degrees.
    private static let tossSpread: Float = 22.5

    /// Lets a player die, or a dead one be hit again (`player_die`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - hit: The hit.
    ///   - damage: How much health it cost.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func killPlayer(
        _ player: EntityNumber, by hit: Hit, damage: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        self[player].angularVelocity = .zero
        self[player].vulnerability = .hurt
        self[player].movement = .toss
        engine[player].state.model2 = .none
        engine[player].state.angles.x = 0
        engine[player].state.angles.z = 0
        engine[player].state.sound = .none
        self[player: player]?.weaponry.sound = .none
        engine[player].box.maximum.z = -8
        engine[player].flags.insert(.deadMonster)
        let wasAlive = self[player].life == .alive
        if wasAlive {
            let newRespawnTime = level.time + 1
            self[player: player]?.respawnTime = newRespawnTime
            lookAtKiller(player, hit, in: engine)
            engine[player: player]?.state.movement.kind = .dead
            announceDeath(of: player, by: hit, in: &engine)
            try tossWeapon(of: player, in: &engine)
            if engine.isDeathmatch {
                // The switch would close a scoreboard that is open already.
                self[player: player]?.panels.remove(.scores)
                switchScoreboard(of: player, in: &engine)
            }
            emptyInventory(of: player, in: engine)
        }
        endPowerUps(of: player)
        self[player].flags.remove(.powerArmor)
        if self[player].health < Self.gibLimit {
            try tearApart(player, damage: damage, in: &engine)
        } else if wasAlive {
            deathCount = (deathCount + 1) % PlayerFrames.deaths.count
            let frames =
                isDucking(player, in: engine) ? PlayerFrames.duckedDeath : PlayerFrames.deaths[deathCount]
            startAnimation(from: frames.lowerBound - 1, to: frames.upperBound, .death, of: player, in: &engine)
            engine.play("*death\(random.next() % 4 + 1).wav", of: player, on: .voice)
        }
        self[player].life = .dead
        engine.link(player)
    }

    /// Takes everything from a player who dies, who gets the keys back in a co-operative game.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func emptyInventory(of player: EntityNumber, in engine: borrowing some GameEngine) {
        guard var record = self[player: player] else { return }
        for index in items.indices {
            if engine.isCooperative, items[index].flags.contains(.key) {
                record.visit.respawnBelongings[index] = record.belongings[index]
            }
            record.belongings[index] = 0
        }
        self[player: player] = record
    }

    /// Turns the view of a dead player to whoever did it (`LookAtKiller`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - hit: The hit.
    ///   - engine: What the game can ask of the server.
    private mutating func lookAtKiller(_ player: EntityNumber, _ hit: Hit, in engine: borrowing some GameEngine) {
        var killer: EntityNumber?
        if let attacker = hit.attacker, attacker != .world, attacker != player {
            killer = attacker
        } else if hit.inflictor != .world, hit.inflictor != player {
            killer = hit.inflictor
        }
        guard let killer else {
            self[player: player]?.killerYaw = engine[player].state.angles.y
            return
        }
        let direction = engine[killer].state.origin - engine[player].state.origin
        var yaw: Float = direction.y > 0 ? 90 : direction.y < 0 ? -90 : 0
        if direction.x != 0 {
            yaw = Float(180 / Double.pi * atan2(Double(direction.y), Double(direction.x)))
        }
        self[player: player]?.killerYaw = yaw < 0 ? yaw + 360 : yaw
    }

    /// Lets a player who dies in a deathmatch drop the weapon, and the quadruple damage if the rules say so
    /// (`TossClientWeapon`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    private mutating func tossWeapon(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard engine.isDeathmatch, let record = self[player: player] else { return }
        let weapon = loadedAmmunition(of: player) != 0 ? record.belongings.weapon : nil
        let now = Float(level.frameNumber)
        let hasQuad =
            engine.deathmatchRules.contains(.dropsQuad) && record.quadEnd > Float(level.frameNumber + 10)
        let spread = weapon != nil && hasQuad ? Self.tossSpread : 0
        if let weapon {
            self[player: player]?.viewAngles.y -= spread
            let dropped = try throwItem(weapon, from: player, in: &engine)
            self[player: player]?.viewAngles.y += spread
            self[dropped].spawnFlags = ItemSpawnFlags.droppedByDead
        }
        if hasQuad, let quad = items.index(ofClass: "item_quad") {
            self[player: player]?.viewAngles.y += spread
            let dropped = try throwItem(quad, from: player, in: &engine)
            self[player: player]?.viewAngles.y -= spread
            self[dropped].spawnFlags |= ItemSpawnFlags.droppedByDead
            self[dropped].touch = .item
            // Whoever finds it gets what is left of it.
            self[dropped].nextThink = Float(
                Double(level.time) + Double(record.quadEnd - now) * LevelState.frameTime)
            self[dropped].think = .free
        }
    }

    // MARK: Bodies

    /// Leaves a copy of a dead player's body behind, in the place of the oldest one (`CopyToBodyQue`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func leaveBody(of player: EntityNumber, in engine: inout some GameEngine) {
        guard let body = EntityNumber(session.maximumPlayers + level.nextBody + 1) else { return }
        level.nextBody = (level.nextBody + 1) % Self.bodyCount
        engine.unlink(player)
        engine.unlink(body)
        let source = engine[player]
        engine[body].state = source.state
        engine[body].state.number = body
        engine[body].flags = source.flags
        engine[body].box = source.box
        engine[body].absoluteBox = source.absoluteBox
        engine[body].size = source.size
        engine[body].solidity = source.solidity
        engine[body].clipMask = source.clipMask
        engine[body].owner = source.owner
        self[body].movement = self[player].movement
        self[body].death = .body
        self[body].vulnerability = .hurt
        engine.link(body)
    }

    /// Lets a body that a player left behind fall to pieces if it is hit hard (`body_die`).
    ///
    /// - Parameters:
    ///   - body: The body.
    ///   - damage: How much health the hit cost.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func hitBody(
        _ body: EntityNumber, damage: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard self[body].health < Self.gibLimit else { return }
        try tearApart(body, sinking: 48, damage: damage, in: &engine)
    }

    /// Tears a player or a body into pieces.
    ///
    /// - Parameters:
    ///   - number: The player or the body.
    ///   - depth: How much lower the head begins, in units.
    ///   - damage: How much health the hit cost.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    private mutating func tearApart(
        _ number: EntityNumber, sinking depth: Float = 0, damage: Int32, in engine: inout some GameEngine
    ) throws(EngineError) {
        engine.play("misc/udeath.wav", of: number, on: .body)
        for _ in 0..<4 {
            try throwGib(
                from: number, "models/objects/gibs/sm_meat/tris.md2", damage: damage, .organic, in: &engine)
        }
        if depth != 0 { engine[number].state.origin.z -= depth }
        throwPlayerHead(of: number, damage: damage, in: &engine)
        self[number].vulnerability = .none
    }

    /// Leaves only the head or the skull of a player, who sees the level from it (`ThrowClientHead`).
    ///
    /// - Parameters:
    ///   - number: The player or the body.
    ///   - damage: How much health the hit cost.
    ///   - engine: What the game can ask of the server.
    private mutating func throwPlayerHead(of number: EntityNumber, damage: Int32, in engine: inout some GameEngine) {
        let hasFace = random.next() & 1 != 0
        // The second skin of the head is the player's.
        engine[number].state.skin = hasFace ? 1 : 0
        engine[number].state.origin.z += 32
        engine[number].state.frame = 0
        engine.setModel("models/objects/gibs/\(hasFace ? "head2" : "skull")/tris.md2", of: number)
        engine[number].box = BoundingBox(from: SIMD3(-16, -16, 0), to: SIMD3(16, 16, 16))
        engine[number].solidity = .none
        engine[number].state.effects = .gib
        engine[number].state.sound = .none
        self[number].vulnerability = .none
        self[number].flags.insert(.ignoresKnockback)
        self[number].movement = .bounce
        let push = gibVelocity(for: damage)
        self[number].velocity += push
        if isPlayer(number) {
            self[player: number]?.animation.priority = .death
            self[player: number]?.animation.end = 0
        } else {
            self[number].think = nil
            self[number].nextThink = 0
        }
        engine.link(number)
    }
}
