// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Collision
import Quake2FileSystem
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2Server
import Quake2TestSupport
import Testing

@Suite("The world with entities in retail maps", .tags(.retailData, .parity), .enabled(if: RetailData.isAvailable))
struct RetailWorldTests {
    /// The maps of the capture, each with its game and the seed of its first row.
    static let maps = [
        ("maps/base1.bsp", "", 0x6100), ("maps/strike.bsp", "", 0x6110), ("maps/rhangar1.bsp", "rogue", 0x6120),
    ]

    @Test("T6.1: links, box queries, contents and traces with 255 entities, bit for bit", arguments: maps)
    func everyRow(name: String, game: String, seed: Int) throws {
        let stage = try RetailData.installed.get().staged()
        let files = try GameFileSystem(GameFolders(data: stage.url), game: try #require(GameFolder(game)))
        let file = try BSPFile(try #require(files.file(named: name)).contents(), name: name)
        let map = CollisionMap(file)
        let rows = try Fixture(named: "reference-world.tsv").rows.filter { $0[0] == name }
        #expect(rows.count == 4)
        for (index, row) in rows.enumerated() {
            var crowd = SeededCrowd(map: map, seed: UInt64(seed + index))
            #expect(crowd.run() == Array(row[2...]), "row \(index)")
        }
    }
}
