// SPDX-License-Identifier: GPL-2.0-or-later
// InitClientPersistant, InitClientResp, SaveClientData, FetchClientEntData, PutClientInServer, ClientBeginDeathmatch,
// and ClientBegin of id's game/p_client.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The box of a player who stands.
    static let playerBox = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))

    /// How long a player who has just come can't move, in eighths of a hundredth of a second.
    static let arrivalPause: UInt8 = 14

    // MARK: Belongings

    /// Returns what a player has at the beginning of a game (`InitClientPersistant`).
    ///
    /// - Returns: A blaster, and room for ammunition.
    func freshBelongings() -> Belongings {
        var belongings = Belongings()
        if let blaster = items.index(named: "Blaster") {
            belongings.selectedItem = blaster
            belongings[blaster] = 1
            belongings.weapon = blaster
        }
        belongings.savedHealth = 100
        belongings.maximumHealth = 100
        belongings.limits = AmmunitionLimits(
            bullets: 200, shells: 100, rockets: 50, grenades: 50, cells: 200, slugs: 50)
        belongings.isConnected = true
        return belongings
    }

    /// Begins to count a player's time and points on this map (`InitClientResp`).
    ///
    /// - Parameter player: The player.
    mutating func beginVisit(of player: EntityNumber) {
        guard let belongings = self[player: player]?.belongings else { return }
        var visit = PlayerVisit()
        visit.enterFrame = level.frameNumber
        visit.respawnBelongings = belongings
        self[player: player]?.visit = visit
    }

    /// Keeps the players' health and flags for the next map, before all entities go away (`SaveClientData`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    mutating func savePlayers(in engine: borrowing some GameEngine) {
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse, let record = self[player: player] else {
                continue
            }
            var belongings = record.belongings
            belongings.savedHealth = self[player].health
            belongings.maximumHealth = self[player].maximumHealth
            belongings.savedFlags = self[player].flags.intersection([.godMode, .noTarget, .powerArmor])
            if engine.isCooperative { belongings.savedScore = record.visit.score }
            self[player: player]?.belongings = belongings
        }
    }

    // MARK: Coming into the level

    /// Puts a player into the map after connecting, or after a change of the map (`ClientBegin`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func begin(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if engine[player].isInUse, !engine.isDeathmatch {
            // The player was in a saved game. The player's machine has forgotten where it looked, which the server
            // makes good.
            let angles = engine[player: player]?.state.viewAngles ?? .zero
            engine[player: player]?.state.movement.angleOffsets = Self.shortAngles(angles)
        } else {
            prepare(player, in: &engine)
            self[player].className = "player"
            beginVisit(of: player)
            try putIn(player, in: &engine)
        }
        if level.intermissionStart != 0 {
            moveToIntermission(player, in: &engine)
        } else if engine.isDeathmatch || session.maximumPlayers > 1 {
            showArrival(.login, of: player, in: &engine)
        }
        if engine.isDeathmatch || session.maximumPlayers > 1 && level.intermissionStart == 0 {
            engine.broadcast("\(self[player: player]?.belongings.name ?? "") entered the game\n", level: .high)
        }
        // Everything that the player sees must be right from the first frame.
        try endFrame(of: player, in: &engine)
    }

    /// Places a player at a start of the map with all that a new life begins with (`PutClientInServer`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the map has no start.
    mutating func putIn(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        // The place is chosen while the player still counts as dead, so that it isn't far from the player's own body.
        let start = try startPlace(for: player, in: &engine)
        renewRecord(of: player, in: &engine)
        guard let record = self[player: player] else { return }
        self[player].health = record.belongings.savedHealth
        self[player].maximumHealth = record.belongings.maximumHealth
        self[player].flags.formUnion(record.belongings.savedFlags)
        if engine.isCooperative { self[player: player]?.visit.score = record.belongings.savedScore }
        embody(player, in: &engine)
        place(player, at: start, in: &engine)
        if record.belongings.wantsToWatch {
            self[player: player]?.visit.isSpectator = true
            self[player].movement = .noClip
            engine[player].solidity = .none
            engine[player].flags.insert(.hidden)
            engine[player: player]?.state.gunModel = .none
            engine.link(player)
            return
        }
        self[player: player]?.visit.isSpectator = false
        _ = try clearSpace(for: player, in: &engine)
        engine.link(player)
        self[player: player]?.weaponry.nextWeapon = record.belongings.weapon
        try changeWeapon(of: player, in: &engine)
    }

    /// Forgets all of a player's last life but what the kind of game lets a player keep.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func renewRecord(of player: EntityNumber, in engine: inout some GameEngine) {
        guard let old = self[player: player] else { return }
        var settings = old.belongings.userInfo
        var visit = old.visit
        if engine.isDeathmatch {
            let fresh = freshBelongings()
            self[player: player]?.belongings = fresh
            takeOver(&settings, of: player, in: &engine)
        } else if engine.isCooperative {
            visit.respawnBelongings.toldObjectiveChanges = old.belongings.toldObjectiveChanges
            visit.respawnBelongings.objectiveBlinks = old.belongings.objectiveBlinks
            self[player: player]?.belongings = visit.respawnBelongings
            takeOver(&settings, of: player, in: &engine)
            if let saved = self[player: player]?.belongings.savedScore, visit.score > saved {
                self[player: player]?.belongings.savedScore = visit.score
            }
        } else {
            visit = PlayerVisit()
        }
        var record = PlayerRecord()
        record.belongings = self[player: player]?.belongings ?? Belongings()
        if record.belongings.savedHealth <= 0 {
            // id's code also forgot the player's name and settings here.
            let kept = record.belongings
            record.belongings = freshBelongings()
            record.belongings.userInfo = kept.userInfo
            record.belongings.name = kept.name
            record.belongings.hand = kept.hand
            record.belongings.wantsToWatch = kept.wantsToWatch
            record.belongings.savedScore = kept.savedScore
        }
        record.visit = visit
        self[player: player] = record
        engine[player: player] = SharedPlayer()
    }

    /// Gives a player a living body.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func embody(_ player: EntityNumber, in engine: inout some GameEngine) {
        self[player].ground = nil
        self[player].vulnerability = .aimedAt
        self[player].movement = .walk
        self[player].viewHeight = 22
        self[player].className = "player"
        self[player].keys.model = "players/male/tris.md2"
        self[player].mass = 200
        self[player].gravity = 1
        self[player].life = .alive
        self[player].airEnd = level.time + 12
        self[player].pain = .player
        self[player].death = .player
        self[player].liquidDepth = 0
        self[player].liquid = []
        self[player].flags.remove(.ignoresKnockback)
        self[player].velocity = .zero
        engine[player].isInUse = true
        engine[player].solidity = .box
        engine[player].clipMask = .playerSolidMask
        engine[player].flags.remove(.deadMonster)
        engine[player].box = Self.playerBox
        engine[player].state.effects = []
        engine[player].state.model = Self.playerModel
        engine[player].state.model2 = Self.playerModel
        engine[player].state.skin = UInt32(player.index - 1)
        engine[player].state.frame = 0
        guard let belongings = self[player: player]?.belongings else { return }
        let newFieldOfView = fieldOfView(from: belongings.userInfo, in: engine)
        engine[player: player]?.state.fieldOfView = newFieldOfView
        let model = belongings.weapon.flatMap { items[$0].viewModel }
        let newGunModel = engine.modelIndex(named: model ?? "")
        engine[player: player]?.state.gunModel = newGunModel
    }

    /// Moves a player to a start, looking where it says.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - start: Where the player stands, and the view angles.
    ///   - engine: What the game can ask of the server.
    private mutating func place(
        _ player: EntityNumber, at start: (origin: SIMD3<Float>, angles: SIMD3<Float>),
        in engine: inout some GameEngine
    ) {
        engine[player: player]?.state.movement.origin = Self.eighths(start.origin)
        // A little higher, to be off the ground for sure.
        let origin = start.origin + SIMD3(0, 0, 1)
        engine[player].state.origin = origin
        engine[player].state.oldOrigin = origin
        let commandAngles = self[player: player]?.visit.commandAngles ?? .zero
        engine[player: player]?.state.movement.angleOffsets = Self.shortAngles(start.angles - commandAngles)
        let angles = SIMD3(0, start.angles.y, 0)
        engine[player].state.angles = angles
        engine[player: player]?.state.viewAngles = angles
        self[player: player]?.viewAngles = angles
    }

    /// Returns angles as the whole numbers of a player's movement, 65,536 for a full turn (`ANGLE2SHORT`).
    ///
    /// - Parameter angles: The angles in degrees.
    /// - Returns: The numbers.
    static func shortAngles(_ angles: SIMD3<Float>) -> SIMD3<Int16> {
        var result = SIMD3<Int16>.zero
        for axis in 0..<3 {
            result[axis] = Int16(truncatingIfNeeded: Int32(truncatingLikeX86: Double(angles[axis] * 65536 / 360)))
        }
        return result
    }
}
