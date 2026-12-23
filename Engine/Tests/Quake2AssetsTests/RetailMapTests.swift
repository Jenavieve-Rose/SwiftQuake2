// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("The retail maps", .tags(.retailData), .enabled(if: RetailData.isAvailable))
struct RetailMapTests {
    @Test("T3.1: base1 and q2dm1 have what the design document counts", arguments: ["base1", "q2dm1"])
    func pinnedCounts(name: String) throws {
        let files = try RetailAssets().fileSystem(for: "baseq2")
        let bytes = try #require(files.file(named: "maps/\(name).bsp")).contents()
        let map = try BSPFile(bytes, name: name)
        let entities = try map.entities()
        let counts = [
            entities.count, map.faces.count, map.leafs.count, map.brushes.count, map.visibility?.clusterCount ?? 0,
        ]
        if name == "base1" {
            #expect(counts == [634, 7905, 5238, 1765, 1446])
            #expect([map.vertices.count, map.models.count, map.areas.count] == [10_550, 35, 3])
            #expect(entities[0]["sky"] == "unit1_")
            #expect(entities.contains { $0["map"]?.hasPrefix("base2") == true })
        } else {
            #expect(counts == [204, 3282, 2250, 960, 925])
        }
    }

    @Test(
        "T3.2, B-1.14: every map loads, checks out and has what id's loader counts", .tags(.parity, .long),
        arguments: RetailAssets.archives)
    func everyMap(archive: String) async throws {
        let rows = try Fixture(named: "reference-maps.tsv").rows.filter { $0[0] == archive }
        let files = try await RetailAssets().files(in: archive, extension: "bsp")
        #expect(files.map(\.name) == rows.map { $0[1] })
        let results = try await StageExecution.parallel.map(files) { file throws(MalformedDataError) in
            let map = try BSPFile(file.bytes, name: file.name)
            // Bug B-1.14: id's code read a letter past ASCII as a space, so a map with one would now differ.
            let isASCII = map.entityText.utf8.count == map.entityText.unicodeScalars.count
            return (
                row: try Self.row(for: map), differences: Self.differences(between: map, and: file.bytes),
                isASCII: isASCII
            )
        }
        for (result, row) in zip(results, rows) {
            #expect(result.row == Array(row.dropFirst(2)), "\(row[1])")
            #expect(result.differences == [], "\(row[1])")
            #expect(result.isASCII, "\(row[1])")
        }
    }

    /// Returns a map's numbers as the reference writes them.
    ///
    /// - Parameter map: The map.
    /// - Returns: The columns after the map's name.
    /// - Throws: `MalformedDataError` if the text of the objects can't be split.
    private static func row(for map: BSPFile) throws(MalformedDataError) -> [String] {
        let checksum = String(map.checksum, radix: 16)
        let counts = [
            map.planes.count, map.nodes.count, map.leafs.count, map.leafBrushes.count, map.textures.count,
            map.brushes.count, map.brushSides.count, map.models.count, map.areas.count, map.areaPortals.count,
            (map.leafs.compactMap(\.cluster).max() ?? -1) + 1,
        ]
        // The words of the text as COM_Parse gives them, each with its zero.
        var parser = TextParser(map.entityText)
        var digest = AssetDigest()
        var wordCount = 0
        while let word = parser.next() {
            digest.add(word.latin1Bytes + [0])
            wordCount += 1
        }
        let entityCount = try map.entities().count
        return [String(repeating: "0", count: 8 - checksum.count) + checksum] + counts.map { String($0) }
            + [String(map.visibility?.byteCount ?? 0), String(map.entityText.unicodeScalars.count + 1)]
            + [String(entityCount), String(wordCount), digest.text]
    }

    /// Returns the lumps that don't come back when a map's records are written again.
    ///
    /// - Parameters:
    ///   - map: The map.
    ///   - bytes: The file it came from.
    /// - Returns: The lumps that differ, which should be none.
    private static func differences(between map: BSPFile, and bytes: [UInt8]) -> [BSPLump] {
        BSPLump.allCases.filter { lump in
            guard let encoded = map.encoded(lump) else { return false }
            let place = 8 + lump.rawValue * 8
            let numbers = [place, place + 4].map { start in
                bytes[start..<start + 4].reversed().reduce(0) { $0 << 8 | Int($1) }
            }
            return encoded != Array(bytes[numbers[0]..<numbers[0] + numbers[1]])
        }
    }
}
