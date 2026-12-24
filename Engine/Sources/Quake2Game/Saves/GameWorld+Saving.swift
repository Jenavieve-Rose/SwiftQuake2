// SPDX-License-Identifier: GPL-2.0-or-later
// WriteGame, ReadGame, WriteLevel and ReadLevel of id's game/g_save.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: The players

    /// Returns what all levels share (`WriteGame`).
    ///
    /// - Parameters:
    ///   - isAutosave: `true` if the players have only just come to the level. They then keep their weapons when they
    ///     join again, although the level doesn't have them yet.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The state.
    mutating func savedSession(isAutosave: Bool, in engine: inout some GameEngine) -> SavedSession {
        if !isAutosave { savePlayers(in: engine) }
        var session = session
        session.isAutosaved = isAutosave
        let shared = players.indices.map { index in
            EntityNumber(index + 1).flatMap { engine[player: $0] } ?? SharedPlayer()
        }
        return SavedSession(session: session, players: players, sharedPlayers: shared)
    }

    /// Puts back what all levels share, in a game that has started (`ReadGame`).
    ///
    /// - Parameters:
    ///   - saved: The state, which ``accepts(_:playerCount:)`` has passed.
    ///   - engine: What the game can ask of the server.
    mutating func restore(_ saved: SavedSession, in engine: inout some GameEngine) {
        session = saved.session
        players = saved.players
        for (index, player) in saved.sharedPlayers.enumerated() {
            if let number = EntityNumber(index + 1) { engine[player: number] = player }
        }
    }

    // MARK: The level

    /// Returns everything in the level (`WriteLevel`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    /// - Returns: The state.
    func savedLevel(in engine: inout some GameEngine) -> SavedLevel {
        let places = (0..<engine.entityCount).compactMap { EntityNumber($0) }
        let used = places.filter { engine[$0].isInUse }
        // A player who leaves the level is no longer in use, but still linked.
        let links = engine.linkOrder.filter { used.contains($0) }
        return SavedLevel(
            level: level,
            generations: places.map { engine[$0].generation },
            freeTimes: places.map { engine[$0].isInUse ? 0 : self[$0].freeTime },
            entities: used.map { SavedEntity(number: $0, shared: engine[$0], own: self[$0]) },
            links: links,
            leftovers: SavedLeftovers(
                random: random, spawnKeys: spawnKeys, enemyView: enemyView, quadFramesLeft: quadFramesLeft,
                painCount: painCount, deathCount: deathCount, causeOfDeath: causeOfDeath,
                windSound: windSound, smallMeatModel: smallMeatModel))
    }

    /// Puts a level back in place of the one that was just made from its map (`ReadLevel`).
    ///
    /// On a return to a level of the unit, everything is as id's game leaves it: the entities are linked anew in the
    /// order of their numbers, free places can be used at once, and triggers from other levels look again whether
    /// they may fire. A saved game goes on exactly where it was.
    ///
    /// - Parameters:
    ///   - saved: The level, which ``accepts(_:with:)`` has passed.
    ///   - isReturn: `true` if the players come back from another level, `false` if a saved game is loaded.
    ///   - engine: What the game can ask of the server.
    mutating func restore(_ saved: SavedLevel, isReturn: Bool, in engine: inout some GameEngine) {
        for number in (0..<engine.entityCount).compactMap({ EntityNumber($0) }) { engine.unlink(number) }
        removeAllEntities(in: &engine)
        for (index, generation) in saved.generations.enumerated() {
            if let number = EntityNumber(index) { engine[number].generation = generation }
        }
        level = saved.level
        let last = saved.entities.last?.number.index ?? 0
        engine.entityCount = isReturn ? max(session.maximumPlayers, last) + 1 : saved.generations.count
        for entity in saved.entities {
            engine[entity.number] = entity.shared
            self[entity.number] = entity.own
        }
        if isReturn {
            // id's game kept the start of the trail outside the level.
            level.trail.head = 0
            for entity in saved.entities { engine.link(entity.number) }
            wakeCrossLevelTargets(in: engine)
        } else {
            restoreFreePlaces(saved.freeTimes, in: engine)
            engine.restoreLinks(saved.links)
            restore(saved.leftovers)
        }
        for index in players.indices { players[index].belongings.isConnected = false }
    }

    /// Lets the triggers that wait for other levels look again (the end of `ReadLevel`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    private mutating func wakeCrossLevelTargets(in engine: borrowing some GameEngine) {
        for number in (0..<engine.entityCount).compactMap({ EntityNumber($0) })
        where engine[number].isInUse && self[number].className == "target_crosslevel_target" {
            self[number].nextThink = level.time + self[number].delay
        }
    }

    /// Marks the free places as they were, so that new entities take the same ones.
    ///
    /// - Parameters:
    ///   - times: When each place became free, or 0.
    ///   - engine: What the game can ask of the server.
    private mutating func restoreFreePlaces(_ times: [Float], in engine: borrowing some GameEngine) {
        for (index, time) in times.enumerated() where time != 0 {
            guard let number = EntityNumber(index), !engine[number].isInUse else { continue }
            self[number].className = "freed"
            self[number].freeTime = time
        }
    }

    /// Puts back what id's game kept outside the level.
    ///
    /// - Parameter saved: The values.
    private mutating func restore(_ saved: SavedLeftovers) {
        random = saved.random
        spawnKeys = saved.spawnKeys
        enemyView = saved.enemyView
        quadFramesLeft = saved.quadFramesLeft
        painCount = saved.painCount
        deathCount = saved.deathCount
        causeOfDeath = saved.causeOfDeath
        windSound = saved.windSound
        smallMeatModel = saved.smallMeatModel
    }
}
