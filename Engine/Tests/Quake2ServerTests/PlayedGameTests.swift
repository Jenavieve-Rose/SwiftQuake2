// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2FileSystem
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// The base game with clients who join, move, shoot and type, without monsters (design doc, D-24).
@Suite("The game with its players", .tags(.retailData, .parity), .enabled(if: RetailData.isAvailable))
@ServerActor
struct PlayedGameTests {
    @Test("T8.1 and T8.3: 2,000 frames of one player on base1, bit for bit")
    func alone() async throws { try await compare(.base1) }

    @Test("T8.2: every weapon against a player and a wall, bit for bit")
    func armoury() async throws { try await compare(.armoury) }

    @Test("T8.4: 2,000 frames of a deathmatch for four, bit for bit")
    func frags() async throws { try await compare(.frags) }

    @Test("T8.5: three players together through a change of level, bit for bit")
    func partners() async throws { try await compare(.partners) }

    @Test("T8.6: talk, passwords, watchers and refused addresses, bit for bit")
    func chat() async throws { try await compare(.chat) }

    @Test("T8.1: players who drown, burn and run out of ammunition, bit for bit")
    func wet() async throws { try await compare(.wet) }

    @Test("T8.5: places that the map lacks, and players who come dead into a level, bit for bit")
    func guests() async throws { try await compare(.guests) }

    /// Plays a run, and compares every packet and every value of the game with id's.
    ///
    /// - Parameter run: The run.
    /// - Throws: An error if the level ends or a file is missing.
    private func compare(_ run: PlayedRun) async throws {
        var run = run
        let expected = try Fixture(named: "reference-played-\(run.name).tsv").rows
        #expect(expected.count == run.steps / 100)
        let folder = try TemporaryFolder()
        let stage = try RetailData.installed.get().staged()
        let files = try GameFileSystem(GameFolders(data: stage.url, writeRoot: folder.url))
        let transport = ScriptedTransport()
        // Phase 8's reference has no monsters.
        let server = GameServer(files: files, transport: transport) {
            var game = BaseGame()
            game.world.hasMonsters = false
            return game
        }
        try await run.play(on: server, transport: transport) { index, row in
            if PacketListing.shared == nil { try #require(row == expected[index]) }
        }
    }
}
