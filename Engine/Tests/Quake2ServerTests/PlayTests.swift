// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2FileSystem
import Quake2Server
import Quake2TestSupport
import Testing

@Suite(
    "The server with a game and its players", .serialized, .tags(.retailData, .parity),
    .enabled(if: RetailData.isAvailable))
struct PlayTests {
    @Test("T6.2: 500 frames for one player, bit for bit", arguments: ["0", "1"])
    func alone(parallel: String) async throws {
        try await compare(.alone, with: "alone", parallel: parallel)
    }

    @Test("T6.4: 32 players, bit for bit", arguments: ["0", "1"])
    func crowd(parallel: String) async throws {
        try await compare(.crowd, with: "crowd", parallel: parallel)
    }

    @Test("T6.5: lost, late and repeated commands, bit for bit", arguments: ["0", "1"])
    func lossy(parallel: String) async throws {
        try await compare(.lossy, with: "lossy", parallel: parallel)
    }

    @Test("T6.6: players who leave, time out and join again, bit for bit", arguments: ["0", "1"])
    func wild(parallel: String) async throws {
        try await compare(.wild, with: "wild", parallel: parallel)
    }

    @Test("T6.6: the same in a cooperative game, bit for bit", arguments: ["0", "1"])
    func together(parallel: String) async throws {
        try await compare(.together, with: "together", parallel: parallel)
    }

    /// Runs the scripted game, and compares every packet with id's server.
    ///
    /// - Parameters:
    ///   - run: The run.
    ///   - name: The run's name in the reference's program.
    ///   - parallel: The value of `com_parallel`.
    /// - Throws: An error if the level ends or a file is missing.
    private func compare(_ run: ScriptedRun, with name: String, parallel: String) async throws {
        let stage = try RetailData.installed.get().staged()
        let files = try GameFileSystem(GameFolders(data: stage.url))
        let transport = ScriptedTransport()
        let server = await GameServer(files: files, transport: transport) { ScriptedGame() }
        await server.setParallel(parallel)
        let rows = try await run.rows(on: server, transport: transport)
        let expected = try Fixture(named: "reference-play-\(name).tsv").rows
        #expect(rows.count == expected.count)
        for (row, expectedRow) in zip(rows, expected) { try #require(row == expectedRow) }
    }
}

extension GameServer {
    /// Says whether the frames are made side by side.
    ///
    /// - Parameter text: 0 or 1.
    fileprivate func setParallel(_ text: String) {
        variables.set("com_parallel", to: text)
    }
}
