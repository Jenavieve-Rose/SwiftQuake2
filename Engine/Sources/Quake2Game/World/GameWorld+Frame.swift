// SPDX-License-Identifier: GPL-2.0-or-later
// G_RunFrame of id's game/g_main.c, AI_SetSightClient of g_ai.c and InitGame of g_save.c.
import Quake2Commands
public import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Gets ready for a game, before its first level (`InitGame`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    public mutating func start(in engine: inout some GameEngine) {
        engine.log("==== InitGame ====\n")
        for (name, value, flags) in Self.variables { engine.variables.register(name, default: value, flags: flags) }
        let playerCount = Int32(truncatingLikeX86: Double(engine.value(of: "maxclients")))
        let entityCount = Int32(truncatingLikeX86: Double(engine.value(of: "maxentities")))
        session = SessionState()
        addressFilters = AddressFilterList()
        session.maximumPlayers = Int(min(max(playerCount, 1), 256))
        let fewest = session.maximumPlayers + Self.bodyCount + 1
        session.maximumEntities = min(max(Int(entityCount), fewest), 1024)
        players = Array(repeating: PlayerRecord(), count: session.maximumPlayers)
        removeAllEntities(in: &engine)
        engine.entityCount = session.maximumPlayers + 1
    }

    /// Lets a tenth of a second pass (`G_RunFrame`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func runFrame(in engine: inout some GameEngine) throws(EngineError) {
        level.frameNumber += 1
        level.time = Float(Double(level.frameNumber) * LevelState.frameTime)
        chooseSightedPlayer(in: engine)
        if level.leavesIntermission {
            try leaveLevel(in: &engine)
            return
        }
        // Entities that appear during the frame have their turn too.
        var index = 0
        while index < engine.entityCount, let number = EntityNumber(index) {
            index += 1
            guard engine[number].isInUse else { continue }
            level.currentEntity = engine.reference(to: number)
            engine[number].state.oldOrigin = engine[number].state.origin
            checkGroundMoved(under: number, in: &engine)
            if isPlayer(number) {
                if runsPlayers { try beginFrame(of: number, in: &engine) }
                continue
            }
            try runEntity(number, in: &engine)
        }
        try checkDeathmatchEnd(in: &engine)
        showNeededPasswords(in: &engine)
        try endPlayerFrames(in: &engine)
    }

    /// Lets an entity lose its ground if the ground has moved or gone away.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    private mutating func checkGroundMoved(under number: EntityNumber, in engine: inout some GameEngine) {
        guard self[number].ground != nil else { return }
        if let ground = engine.entity(self[number].ground),
            engine[ground].linkCount == self[number].groundLinkCount
        {
            return
        }
        self[number].ground = nil
        if self[number].flags.isDisjoint(with: [.swims, .flies]), engine[number].flags.contains(.monster) {
            checkGround(of: number, in: &engine)
        }
    }

    /// Chooses the player whom the monsters may see in this frame, each in turn (`AI_SetSightClient`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    private mutating func chooseSightedPlayer(in engine: borrowing some GameEngine) {
        let start = engine.entity(level.sightClient)?.index ?? 1
        level.sightClient = nil
        for step in 1...session.maximumPlayers {
            guard let player = EntityNumber((start - 1 + step) % session.maximumPlayers + 1) else { continue }
            if engine[player].isInUse, self[player].health > 0, !self[player].flags.contains(.noTarget) {
                level.sightClient = engine.reference(to: player)
                return
            }
        }
    }

    /// The console variables of the game, with their first values.
    private static let variables: [(String, String, ConsoleVariable.Flags)] = [
        ("gun_x", "0", []), ("gun_y", "0", []), ("gun_z", "0", []),
        ("sv_rollspeed", "200", []), ("sv_rollangle", "2", []),
        ("sv_maxvelocity", "2000", []), ("sv_gravity", "800", []),
        ("dedicated", "0", .writeProtected),
        ("cheats", "0", [.serverInfo, .latch]), ("gamename", "baseq2", [.serverInfo, .latch]),
        ("maxclients", "4", [.serverInfo, .latch]), ("maxspectators", "4", .serverInfo),
        ("deathmatch", "0", .latch), ("coop", "0", .latch), ("skill", "1", .latch),
        ("maxentities", "1024", .latch),
        ("dmflags", "0", .serverInfo), ("fraglimit", "0", .serverInfo), ("timelimit", "0", .serverInfo),
        ("needpass", "0", .serverInfo), ("password", "", .userInfo), ("spectator_password", "", .userInfo),
        ("filterban", "1", []),
        ("g_select_empty", "0", .archive),
        ("run_pitch", "0.002", []), ("run_roll", "0.005", []),
        ("bob_up", "0.005", []), ("bob_pitch", "0.002", []), ("bob_roll", "0.002", []),
        ("flood_msgs", "4", []), ("flood_persecond", "4", []), ("flood_waitdelay", "10", []),
        ("sv_maplist", "", []),
    ]
}
