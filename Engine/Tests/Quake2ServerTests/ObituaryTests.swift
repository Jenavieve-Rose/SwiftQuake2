// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2Networking
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// What everyone is told when a player dies (`ClientObituary` of id's `p_client.c`).
@Suite("Obituaries")
@ServerActor
struct ObituaryTests {
    /// Lets one player die in a deathmatch and returns what the console shows.
    ///
    /// - Parameters:
    ///   - cause: How the player dies.
    ///   - killer: The number of the player who did it, or `nil` for the map. The one who dies has the number 1.
    ///   - gender: The setting of the one who dies.
    /// - Returns: The line, and the scores of the two players.
    /// - Throws: An error if the game doesn't start.
    private func line(
        _ cause: CauseOfDeath, by killer: Int?, gender: String = "male"
    ) async throws -> (text: String, scores: [Int32?]) {
        let starts = [12, 52].map { GameRoom.start(at: $0, "info_player_deathmatch") }
        let room = try await GameRoom(
            entities: starts,
            // The farthest start is chosen, so that nobody appears in another player.
            settings: ["deathmatch": "1", "maxclients": "2", "dedicated": "1", "dmflags": "512"])
        let victim = try room.enter(1, settings: #"\name\Ann\skin\male/grunt\gender\"# + gender)
        let other = try room.enter(2, settings: #"\name\Bob\skin\male/grunt"#)
        _ = room.console
        try room.kill(victim, by: killer.flatMap { EntityNumber($0) }, cause: cause)
        return (room.console, [victim, other].map { room.world[player: $0]?.visit.score })
    }

    @Test(
        "What the map does",
        arguments: [
            (CauseOfDeath.suicide, "suicides"), (.falling, "cratered"), (.crush, "was squished"),
            (.water, "sank like a rock"), (.slime, "melted"), (.lava, "does a back flip into the lava"),
            (.explosive, "blew up"), (.barrel, "blew up"), (.exit, "found a way out"), (.laser, "saw the light"),
            (.mapBlaster, "got blasted"), (.bomb, "was in the wrong place"), (.splash, "was in the wrong place"),
            (.trigger, "was in the wrong place"), (.unknown, "died"),
        ])
    func accidents(cause: CauseOfDeath, words: String) async throws {
        let (text, scores) = try await line(cause, by: nil)
        #expect(text == "Ann \(words).\n")
        #expect(scores == [-1, 0])
    }

    @Test(
        "What players do to themselves",
        arguments: [
            (CauseOfDeath.heldGrenade, "male", "tried to put the pin back in"),
            (.handGrenadeSplash, "male", "tripped on his own grenade"),
            (.grenadeSplash, "female", "tripped on her own grenade"),
            (.grenadeSplash, "none", "tripped on its own grenade"), (.rocketSplash, "male", "blew himself up"),
            (.rocketSplash, "female", "blew herself up"), (.rocketSplash, "none", "blew itself up"),
            (.bfgBlast, "male", "should have used a smaller gun"), (.rocket, "none", "killed itself"),
            (.rocket, "female", "killed herself"), (.rocket, "male", "killed himself"),
        ])
    func mishaps(cause: CauseOfDeath, gender: String, words: String) async throws {
        let (text, scores) = try await line(cause, by: 1, gender: gender)
        #expect(text == "Ann \(words).\n")
        #expect(scores == [-1, 0])
    }

    @Test(
        "What others do",
        arguments: [
            (CauseOfDeath.blaster, "was blasted by Bob"), (.shotgun, "was gunned down by Bob"),
            (.superShotgun, "was blown away by Bob's super shotgun"), (.machineGun, "was machinegunned by Bob"),
            (.chaingun, "was cut in half by Bob's chaingun"), (.grenade, "was popped by Bob's grenade"),
            (.grenadeSplash, "was shredded by Bob's shrapnel"), (.rocket, "ate Bob's rocket"),
            (.rocketSplash, "almost dodged Bob's rocket"), (.hyperblaster, "was melted by Bob's hyperblaster"),
            (.railgun, "was railed by Bob"), (.bfgLaser, "saw the pretty lights from Bob's BFG"),
            (.bfgBlast, "was disintegrated by Bob's BFG blast"), (.bfgEffect, "couldn't hide from Bob's BFG"),
            (.handGrenade, "caught Bob's handgrenade"), (.handGrenadeSplash, "didn't see Bob's handgrenade"),
            (.heldGrenade, "feels Bob's pain"), (.telefrag, "tried to invade Bob's personal space"),
        ])
    func kills(cause: CauseOfDeath, words: String) async throws {
        let (text, scores) = try await line(cause, by: 2)
        #expect(text == "Ann \(words)\n")
        #expect(scores == [0, 1])
    }
}
