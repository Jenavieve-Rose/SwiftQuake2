// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Collision
import Quake2Commands
import Quake2Foundation
import Quake2Networking
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// id's bugs in the players and their weapons (`Docs/id-bugs.md`).
@Suite("Bugs of id's players")
@ServerActor
struct PlayerBugTests {
    /// The variables of a deathmatch.
    private static let deathmatch = ["deathmatch": "1", "maxclients": "4"]

    /// Starts a deathmatch.
    ///
    /// - Parameters:
    ///   - places: How far from the left wall players can begin.
    ///   - players: How many players join.
    /// - Returns: The room.
    /// - Throws: An error if the game doesn't start.
    private func deathmatch(places: [Int] = [32], players: Int) async throws -> GameRoom {
        let room = try await GameRoom(
            entities: places.map { GameRoom.start(at: $0, "info_player_deathmatch") }, settings: Self.deathmatch)
        for index in 1...players { try room.enter(index) }
        return room
    }

    @Test("B-8.2: a railgun shot ends although two things are in the same place")
    func endlessShot() async throws {
        let room = try await GameRoom(entities: [GameRoom.start(at: 15)])
        let shooter = try room.enter()
        let victims = try (0..<2).map { _ in try room.addVictim(health: 1000, at: [50, 32, 32]) }
        try room.change { world, engine in
            try world.fireRail(
                from: shooter, at: [36, 32, 32], along: [1, 0, 0], damage: 100, knockback: 0, in: &engine)
        }
        #expect(victims.map { room.world[$0].health } == [900, 900])
    }

    @Test("B-8.7: a player feels the gravity of a trigger_gravity, and a new life has the usual one")
    func gravity() async throws {
        let field = ["classname": "trigger_gravity", "model": "*1", "gravity": "0.5"]
        let room = try await GameRoom(entities: [GameRoom.start(), field], settings: ["coop": "1", "maxclients": "2"])
        let player = try room.enter()
        var command = UserCommand()
        command.milliseconds = 50
        try room.change { world, engine in
            for _ in 0..<2 { try world.move(player, by: command, in: &engine) }
        }
        #expect(room.server.engine[player: player]?.state.movement.gravity == 400)
        try room.change { world, engine in try world.putIn(player, in: &engine) }
        #expect(room.world[player].gravity == 1)
    }

    @Test("B-8.8: a player who comes dead into a level keeps name and settings", arguments: ["0", "1"])
    func deadInNextLevel(cooperative: String) async throws {
        let room = try await GameRoom(
            entities: [GameRoom.start()], settings: ["coop": cooperative, "maxclients": cooperative == "1" ? "4" : "1"])
        let player = try room.enter(settings: #"\name\Zoe\skin\female/athena\hand\2\fov\100"#)
        try room.kill(player)
        try await room.server.run(.gameMap, CommandLine("gamemap *room"))
        try room.enter()
        let belongings = try #require(room.world[player: player]?.belongings)
        #expect(belongings.name == "Zoe")
        #expect(belongings.hand == .center)
        #expect(belongings.userInfo["fov"] == "100")
        #expect(room.world[player].health == 100)
        #expect(room.server.engine[player: player]?.state.fieldOfView == 100)
    }

    @Test("B-8.10 and B-8.12: a dying player's grenade has its own damage, and the count stays above zero")
    func grenadeOfTheDead() async throws {
        let room = try await deathmatch(places: [12, 52], players: 2)
        let players = [try #require(EntityNumber(1)), try #require(EntityNumber(2))]
        let grenades = try #require(room.world.items.index(named: "Grenades"))
        try room.change { world, engine in
            world[player: players[0]]?.quadEnd = 1000
            world[players[1]].health = 1000
            world[player: players[1]]?.belongings.weapon = grenades
            world[player: players[1]]?.weaponry.ammunition = grenades
            world[player: players[1]]?.weaponry.grenadeTime = 5
            try world.changeWeapon(of: players[1], in: &engine)
        }
        #expect(room.world.hasQuad(players[0]))
        // It goes off at once. The one who throws it takes half of its 125, and would lose 200 or more of 500.
        let loss = 1000 - room.world[players[1]].health
        #expect(loss > 30 && loss <= 63)
        #expect(room.world[player: players[1]]?.belongings[grenades] == 0)
    }

    @Test("B-8.11: nobody begins at one of the two places nearest to another player")
    func nearestStarts() async throws {
        // They come nearer and nearer, so that id's code forgets the second nearest.
        let room = try await deathmatch(places: [48, 28, 12, 56], players: 1)
        let first = try #require(EntityNumber(1))
        let second = try #require(EntityNumber(2))
        try room.change { world, engine in
            engine[first].state.origin = [8, 32, 32]
            for _ in 0..<100 {
                let place = try world.startPlace(for: second, in: &engine)
                #expect(place.origin.x >= 48)
            }
        }
    }

    @Test(
        "B-8.13: a watcher who uses or drops an item goes on to the next player, as in id's game",
        arguments: [
            "invuse", "invdrop",
        ])
    func watcherUsesItem(command: String) async throws {
        let room = try await deathmatch(places: [8, 32, 56], players: 3)
        let players = try (1...3).map { try #require(EntityNumber($0)) }
        try room.change { world, engine in
            world[player: players[0]]?.chaseTarget = engine.reference(to: players[1])
            // The blaster can't be dropped, or the game would look at the choice again and go on once more.
            guard let blaster = world.items.index(named: "Blaster") else { return }
            world[player: players[0]]?.belongings.selectedItem = blaster
            world[player: players[0]]?.belongings[blaster] = 0
        }
        try room.type(command, by: players[0])
        let target = room.world[player: players[0]]?.chaseTarget
        #expect(room.server.engine.entity(target) == players[2])
    }

    @Test("B-8.14: a player who dies sees the scores, whether or not they were open", arguments: [false, true])
    func scoresAtDeath(wereOpen: Bool) async throws {
        let room = try await deathmatch(players: 1)
        let player = try #require(EntityNumber(1))
        if wereOpen { try room.type("score", by: player) }
        #expect(room.world[player: player]?.panels.contains(.scores) == wereOpen)
        try room.kill(player)
        #expect(room.world[player: player]?.panels.contains(.scores) == true)
    }
}
