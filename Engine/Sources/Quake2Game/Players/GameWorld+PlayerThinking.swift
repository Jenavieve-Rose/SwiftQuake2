// SPDX-License-Identifier: GPL-2.0-or-later
// ClientThink and ClientBeginServerFrame of id's game/p_client.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// How many seconds the scores stay before a player can go on.
    private static let intermissionPause: Float = 5

    /// How hard a player must push up to jump or to change whom to follow.
    private static let jumpPush: Int16 = 10

    // MARK: Commands of the player's machine

    /// Moves a player by one command, and lets the player touch, shoot or watch (`ClientThink`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - command: The keys, the view and how long they lasted.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func move(
        _ player: EntityNumber, by command: UserCommand, in engine: inout some GameEngine
    ) throws(EngineError) {
        level.currentEntity = engine.reference(to: player)
        let buttons = PlayerButtons(rawValue: command.buttons)
        if level.intermissionStart != 0 {
            engine[player: player]?.state.movement.kind = .frozen
            if level.time > level.intermissionStart + Self.intermissionPause, buttons.contains(.any) {
                level.leavesIntermission = true
            }
            return
        }
        if self[player: player]?.chaseTarget != nil {
            self[player: player]?.visit.commandAngles = Self.degrees(command.angles)
        } else {
            try walk(player, by: command, in: &engine)
        }
        guard var record = self[player: player] else { return }
        record.oldButtons = record.buttons
        record.buttons = buttons
        record.latchedButtons.formUnion(buttons.subtracting(record.oldButtons))
        self[player: player] = record
        self[player].lightLevel = Int32(command.lightLevel)
        if record.latchedButtons.contains(.attack) { try attack(by: player, in: &engine) }
        if self[player: player]?.visit.isSpectator == true { chooseWatched(by: player, push: command.up, in: &engine) }
        for index in 1...session.maximumPlayers {
            guard let watcher = EntityNumber(index), engine[watcher].isInUse,
                engine.entity(self[player: watcher]?.chaseTarget) == player
            else { continue }
            followTarget(of: watcher, in: &engine)
        }
    }

    /// Returns the angles of a command in degrees (`SHORT2ANGLE`).
    ///
    /// - Parameter angles: The angles, 65,536 for a full turn.
    /// - Returns: The degrees.
    private static func degrees(_ angles: SIMD3<Int16>) -> SIMD3<Float> {
        var result = SIMD3<Float>.zero
        for axis in 0..<3 { result[axis] = Float(Double(angles[axis]) * (360.0 / 65536)) }
        return result
    }

    /// Moves a player's body, and lets it touch what is in the way.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - command: The command.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func walk(
        _ player: EntityNumber, by command: UserCommand, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard var state = engine[player: player]?.state.movement else { return }
        if self[player].movement == .noClip {
            state.kind = .spectator
        } else if engine[player].state.model != Self.playerModel {
            state.kind = .gib
        } else {
            state.kind = self[player].life == .alive ? .normal : .dead
        }
        // A trigger_gravity may have changed the player's own share of it, which id's code left out.
        let gravity = Int32(truncatingLikeX86: Double(engine.value(of: "sv_gravity") * self[player].gravity))
        state.gravity = Int16(truncatingIfNeeded: gravity)
        state.origin = Self.eighths(engine[player].state.origin)
        state.velocity = Self.eighths(self[player].velocity)
        let mask: Contents = self[player].health > 0 ? .playerSolidMask : .deadSolidMask
        let result = engine.run(
            PlayerMove(
                of: player, from: state, by: command, wasMoved: self[player: player]?.lastMovement != state, mask: mask)
        )
        engine[player: player]?.state.movement = result.state
        self[player: player]?.lastMovement = result.state
        engine[player].state.origin = SIMD3<Float>(result.state.origin) * 0.125
        self[player].velocity = SIMD3<Float>(result.state.velocity) * 0.125
        engine[player].box = result.box
        self[player: player]?.visit.commandAngles = Self.degrees(command.angles)
        let leavesGround = self[player].ground != nil && result.ground == nil
        if leavesGround, result.command.up >= Self.jumpPush, result.liquidDepth == 0 {
            engine.play("*jump1.wav", of: player, on: .voice)
            try makeNoise(.player, by: player, at: engine[player].state.origin, in: &engine)
        }
        self[player].viewHeight = Int32(truncatingLikeX86: Double(result.viewHeight))
        self[player].liquidDepth = Int32(result.liquidDepth)
        self[player].liquid = result.liquid
        self[player].ground = result.ground.map { engine.reference(to: $0) }
        if let ground = result.ground { self[player].groundLinkCount = engine[ground].linkCount }
        look(player, along: result.viewAngles, in: &engine)
        engine.link(player)
        if self[player].movement != .noClip { try touchTriggers(with: player, in: &engine) }
        try touchObstacles(result.touched, with: player, in: &engine)
    }

    /// Turns a player's view, which stays on the killer if the player is dead.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - angles: Where the player wants to look.
    ///   - engine: What the game can ask of the server.
    private mutating func look(
        _ player: EntityNumber, along angles: SIMD3<Float>, in engine: inout some GameEngine
    ) {
        guard self[player].life == .alive else {
            engine[player: player]?.state.viewAngles = SIMD3(-15, self[player: player]?.killerYaw ?? 0, 40)
            return
        }
        self[player: player]?.viewAngles = angles
        engine[player: player]?.state.viewAngles = angles
    }

    /// Lets each thing that a player ran into notice it once.
    ///
    /// - Parameters:
    ///   - touched: The things.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func touchObstacles(
        _ touched: TouchedEntities<EntityNumber>, with player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        for index in 0..<touched.count {
            guard let other = touched[index], !(0..<index).contains(where: { touched[$0] == other }) else { continue }
            try touch(other, by: player, contact: nil, in: &engine)
        }
    }

    // MARK: Shooting and watching

    /// Lets a player shoot at once, or someone who watches begin or end to follow a player.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func attack(by player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard let record = self[player: player] else { return }
        if record.visit.isSpectator {
            self[player: player]?.latchedButtons = []
            if record.chaseTarget != nil {
                self[player: player]?.chaseTarget = nil
                engine[player: player]?.state.movement.flags.remove(.notPredicted)
            } else {
                chaseFirstPlayer(by: player, in: &engine)
            }
        } else if !record.weaponry.hasActed {
            self[player: player]?.weaponry.hasActed = true
            try thinkWithWeapon(of: player, in: &engine)
        }
    }

    /// Lets someone who watches change whom to follow by jumping.
    ///
    /// - Parameters:
    ///   - player: The player who watches.
    ///   - push: How hard the player pushes up.
    ///   - engine: What the game can ask of the server.
    private mutating func chooseWatched(by player: EntityNumber, push: Int16, in engine: inout some GameEngine) {
        guard let flags = engine[player: player]?.state.movement.flags else { return }
        guard push >= Self.jumpPush else {
            engine[player: player]?.state.movement.flags.remove(.jumpHeld)
            return
        }
        guard !flags.contains(.jumpHeld) else { return }
        engine[player: player]?.state.movement.flags.insert(.jumpHeld)
        if self[player: player]?.chaseTarget != nil {
            chaseNext(by: player, step: 1, in: engine)
        } else {
            chaseFirstPlayer(by: player, in: &engine)
        }
    }

    // MARK: Each frame

    /// Lets a player's weapon go on, or a dead player come back, before all other entities move
    /// (`ClientBeginServerFrame`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func beginFrame(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard level.intermissionStart == 0, let record = self[player: player] else { return }
        if engine.isDeathmatch, record.belongings.wantsToWatch != record.visit.isSpectator,
            level.time - record.respawnTime >= 5
        {
            return try switchWatching(of: player, in: &engine)
        }
        if record.weaponry.hasActed || record.visit.isSpectator {
            self[player: player]?.weaponry.hasActed = false
        } else {
            try thinkWithWeapon(of: player, in: &engine)
        }
        guard self[player].life == .alive else {
            // In a deathmatch only the trigger brings a player back.
            let keys = engine.isDeathmatch ? record.latchedButtons.intersection(.attack) : record.latchedButtons
            let isForced = engine.isDeathmatch && engine.deathmatchRules.contains(.forcesRespawn)
            if level.time > record.respawnTime, !keys.isEmpty || isForced {
                try respawn(player, in: &engine)
                self[player: player]?.latchedButtons = []
            }
            return
        }
        if !engine.isDeathmatch { extendTrail(of: player, in: &engine) }
        self[player: player]?.latchedButtons = []
    }
}
