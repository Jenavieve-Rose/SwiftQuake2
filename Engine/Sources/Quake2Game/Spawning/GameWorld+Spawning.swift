// SPDX-License-Identifier: GPL-2.0-or-later
// SpawnEntities, ED_CallSpawn and G_FindTeams of id's game/g_spawn.c, and PlayerTrail_Init of p_trail.c.
import Quake2Commands
import Quake2Foundation
public import Quake2Networking

extension GameWorld {
    /// The bits by which a map leaves an entity out (`SPAWNFLAG_NOT_`).
    private enum LeftOut {
        /// In an easy game.
        static let easy: Int32 = 0x100

        /// In a medium game.
        static let medium: Int32 = 0x200

        /// In a hard game.
        static let hard: Int32 = 0x400

        /// In a deathmatch.
        static let deathmatch: Int32 = 0x800

        /// All these bits, and one for co-operative games that id's code doesn't use.
        static let all: Int32 = 0x1F00
    }

    /// Begins a level with everything that its map places (`SpawnEntities`).
    ///
    /// - Parameters:
    ///   - map: The name of the map.
    ///   - text: What the map says about its entities.
    ///   - spawnPoint: The name of the place where the players begin.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the text is damaged, or the level can't begin.
    mutating func spawnEntities(
        ofMap map: String, text: String, spawnPoint: String, in engine: inout some GameEngine
    ) throws(EngineError) {
        limitSkill(in: &engine)
        level = LevelState()
        removeAllEntities(in: &engine)
        level.mapName = String(map.prefix(63))
        session.spawnPoint = String(spawnPoint.prefix(511))
        var parser = TextParser(text)
        var leftOutCount = 0
        var isFirst = true
        while let brace = parser.next() {
            guard brace.hasPrefix("{") else {
                throw .drop("ED_LoadFromFile: found \(brace) when expecting {")
            }
            let number = isFirst ? EntityNumber.world : try spawn(in: &engine)
            try parseEntity(number, from: &parser, in: &engine)
            if !isFirst {
                correctMapError(of: number)
                if isLeftOut(number, in: engine) {
                    free(number, in: &engine)
                    leftOutCount += 1
                    continue
                }
                self[number].spawnFlags &= ~LeftOut.all
            }
            isFirst = false
            try callSpawn(number, in: &engine)
        }
        engine.log("\(leftOutCount) entities inhibited\n")
        findTeams(in: &engine)
        try placeTrail(in: &engine)
    }

    /// Makes the marks that a player leaves behind, which monsters follow (`PlayerTrail_Init`).
    ///
    /// They are used once there are monsters, in Phase 9.
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    private mutating func placeTrail(in engine: inout some GameEngine) throws(EngineError) {
        guard !engine.isDeathmatch else { return }
        for _ in 0..<8 { self[try spawn(in: &engine)].className = "player_trail" }
    }

    /// Makes the skill one of the four that there are.
    ///
    /// - Parameter engine: What the game can ask of the server.
    private func limitSkill(in engine: inout some GameEngine) {
        let skill = engine.value(of: "skill")
        let limited = min(max(skill.rounded(.down), 0), 3)
        if skill != limited { engine.variables.forceSet("skill", to: limited.fixedPointText) }
    }

    /// Lets one trigger of a retail map be there in a hard game too.
    ///
    /// - Parameter number: The entity.
    private mutating func correctMapError(of number: EntityNumber) {
        guard level.mapName.isEqualIgnoringASCIICase(to: "command"), isClass(number, "trigger_once"),
            self[number].keys.model?.isEqualIgnoringASCIICase(to: "*27") == true
        else { return }
        self[number].spawnFlags &= ~LeftOut.hard
    }

    /// Returns whether the map leaves an entity out of this kind of game.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the entity goes away.
    private func isLeftOut(_ number: EntityNumber, in engine: borrowing some GameEngine) -> Bool {
        let flags = self[number].spawnFlags
        if engine.isDeathmatch { return flags & LeftOut.deathmatch != 0 }
        return switch engine.value(of: "skill") {
        case 0: flags & LeftOut.easy != 0
        case 1: flags & LeftOut.medium != 0
        case 2, 3: flags & LeftOut.hard != 0
        default: false
        }
    }

    /// Makes an entity what its class name says (`ED_CallSpawn`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func callSpawn(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard let name = self[number].className else {
            engine.log("ED_CallSpawn: NULL classname\n")
            return
        }
        if let item = items.indices.first(where: { items[$0].className == name }) {
            spawnItem(number, item, in: &engine)
            return
        }
        let rules = rules
        if try rules.spawn(number, name, world: &self, engine: &engine) { return }
        guard let kind = SpawnClass(rawValue: name) else {
            engine.log("\(name) doesn't have a spawn function\n")
            return
        }
        try spawn(number, kind, in: &engine)
    }

    /// Joins the entities that have the same team (`G_FindTeams`).
    ///
    /// All but the first follow it.
    ///
    /// - Parameter engine: What the game can ask of the server.
    private mutating func findTeams(in engine: inout some GameEngine) {
        var teams: [String: (leader: EntityNumber, last: EntityNumber)] = [:]
        var count = 0
        for index in 1..<max(1, engine.entityCount) {
            guard let number = EntityNumber(index), engine[number].isInUse, let name = self[number].keys.team,
                !self[number].flags.contains(.followsTeam)
            else { continue }
            count += 1
            guard let team = teams[name] else {
                teams[name] = (number, number)
                self[number].teamLeader = engine.reference(to: number)
                continue
            }
            self[team.last].nextInTeam = engine.reference(to: number)
            self[number].teamLeader = engine.reference(to: team.leader)
            self[number].flags.insert(.followsTeam)
            teams[name]?.last = number
        }
        engine.log("\(teams.count) teams with \(count) entities\n")
    }
}
