// SPDX-License-Identifier: GPL-2.0-or-later
import CryptoKit
import Foundation
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("The retail archives", .tags(.retailData), .enabled(if: RetailData.isAvailable))
struct RetailMountTests {
    /// Starts the file system on the player's archives.
    ///
    /// - Parameters:
    ///   - stage: The folder that ``RetailData/staged(media:)`` made.
    ///   - game: The mission pack, or an empty string for the base game.
    /// - Returns: The file system.
    /// - Throws: An error if the archives can't be mounted.
    private func mount(_ stage: TemporaryFolder, game: String = "") throws -> GameFileSystem {
        try GameFileSystem(GameFolders(data: stage.url), game: #require(GameFolder(game)))
    }

    @Test("T2.3: the files that id's archives hold")
    func census() throws {
        let stage = try RetailData.installed.get().staged()
        let base = try mount(stage).archives
        #expect(base.map(\.fileCount) == [2, 279, 3307])
        #expect(base.allSatisfy { $0.faults.isEmpty })
        let names = base.flatMap(\.names).map { $0.lowercased() }
        #expect(Set(names).count == 3386)
        #expect(names.count - Set(names).count == 202)
        #expect(try mount(stage, game: "xatrix").archives.map(\.fileCount) == [832, 2, 279, 3307])
        #expect(try mount(stage, game: "rogue").archives.map(\.fileCount) == [1983, 2, 279, 3307])
    }

    @Test(
        "T2.2, T2.5: every name gives what id's code gives, with com_parallel 0 and 1", .tags(.parity, .long),
        arguments: ["baseq2", "xatrix", "rogue"])
    func everyFile(game: String) async throws {
        let stage = try RetailData.installed.get().staged()
        let row = try #require(Fixture(named: "reference-mount.tsv").rows.first { $0[0] == game })
        let files = try mount(stage, game: game)
        // The reference goes through the archives of baseq2 and then through the mission pack's own.
        let packs = files.archives.filter { !$0.label.contains("/baseq2/") }
        let base = files.archives.filter { $0.label.contains("/baseq2/") }
        let names = (base.reversed() + packs.reversed()).flatMap(\.names)

        let serial = try await files.contents(of: names, execution: .serial)
        let parallel = try await files.contents(of: names, execution: .parallel)
        // Compared outside the macro, which would write out hundreds of megabytes on a difference.
        let isSame = serial == parallel
        #expect(isSame)
        var hash = SHA256()
        var byteCount = 0
        for (name, contents) in zip(names, serial) {
            let bytes = try #require(contents)
            byteCount += bytes.count
            hash.update(data: name.latin1Bytes)
            hash.update(data: bytes)
        }
        let digest = hash.finalize().map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
        #expect(row == [game, String(names.count), String(byteCount), digest])
    }

    @Test(
        "2.5: the cinematics and music tracks beside the archives", arguments: [("", 11), ("xatrix", 8), ("rogue", 7)])
    func media(game: String, cinematicCount: Int) throws {
        let data = try RetailData.installed.get()
        let stage = try data.staged(media: ["video", "music"])
        let files = try mount(stage, game: game)
        #expect(files.musicTracks == Array(2...11))
        let folder = files.game.folderName
        let own = files.cinematicNames.filter {
            files.cinematic(named: $0)?.label.contains("/\(folder)/") == true
        }
        #expect(own.count == cinematicCount)
        for track in files.musicTracks {
            #expect(files.musicTrack(track)?.label.contains("/\(folder)/") == true)
            #expect(try files.musicTrack(track)?.contents().prefix(4) == Array("OggS".utf8)[...])
        }
    }
}
