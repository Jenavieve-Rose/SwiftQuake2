// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Collision
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Visibility and areas in retail maps", .tags(.retailData, .parity), .enabled(if: RetailData.isAvailable))
struct RetailVisibilityTests {
    @Test(
        "T4.3: every map's checksum, clusters and visibility", .tags(.long), arguments: ["baseq2", "xatrix", "rogue"])
    func everyMap(game: String) async throws {
        let maps = try RetailMaps()
        let rows = try Fixture(named: "reference-maps.tsv").rows.filter { $0[0].hasPrefix(game) }
        #expect(rows.count == ["baseq2": 47, "xatrix": 25, "rogue": 32][game])
        let files = try rows.map { try maps.file(named: $0[1], of: game) }
        let results = await StageExecution.parallel.map(files) { Self.row(for: CollisionMap($0)) }
        for (result, row) in zip(results, rows) { #expect(result == Array(row[2...]), "\(row[1])") }
    }

    /// Returns a map's numbers as the reference writes them.
    ///
    /// - Parameter map: The map.
    /// - Returns: The columns after the map's name.
    private static func row(for map: CollisionMap) -> [String] {
        var digest = CollisionDigest()
        for cluster in [nil] + (0..<map.clusterCount).map(Optional.some) {
            digest.add(map.clusters(from: cluster, by: .sight).bytes)
            digest.add(map.clusters(from: cluster, by: .hearing).bytes)
        }
        let checksum = String(map.checksum, radix: 16)
        return [
            String(repeating: "0", count: 8 - checksum.count) + checksum, String(map.clusterCount),
            String(map.models.count), digest.text,
        ]
    }

    @Test(
        "T4.4: doors between areas, opened and closed in a seeded order",
        arguments: [("maps/bunk1.bsp", "baseq2", 0x4400, 24), ("maps/xship.bsp", "xatrix", 0x4401, 13)])
    func areas(name: String, game: String, seed: Int, portalCount: Int) throws {
        let rows = try Fixture(named: "reference-areas.tsv").rows.filter { $0[0] == name }
        #expect(rows.count == 10)
        var areas = AreaConnections(CollisionMap(try RetailMaps().file(named: name, of: game)))
        var generator = SeededGenerator(seed: UInt64(seed))
        for row in rows {
            var digest = CollisionDigest()
            for _ in 0..<50 {
                let portal = generator.number(below: portalCount)
                try #require(Self.set(&areas, portal, isOpen: generator.number(below: 3) != 0))
                Self.add(areas, to: &digest)
            }
            let state = areas.savedState
            digest.add(state)
            try #require(Self.set(&areas, 1, isOpen: false))
            try areas.restore(from: state, name: "test")
            Self.add(areas, to: &digest)
            #expect(digest.text == row[2], "after \(row[1])")
        }
    }

    /// Opens or closes a door, outside of the macros, which can't change anything.
    ///
    /// - Parameters:
    ///   - areas: The areas.
    ///   - number: The door's number.
    ///   - isOpen: Whether it is to be open.
    /// - Returns: Whether there can be such a door.
    private static func set(_ areas: inout AreaConnections, _ number: Int, isOpen: Bool) -> Bool {
        areas.setPortal(number, isOpen: isOpen)
    }

    /// Adds which areas are connected.
    ///
    /// - Parameters:
    ///   - areas: The areas.
    ///   - digest: The digest to add to.
    private static func add(_ areas: AreaConnections, to digest: inout CollisionDigest) {
        for area in 0..<areas.areaCount {
            digest.add(areas.bits(from: area))
            for other in 0..<areas.areaCount { digest.add(areas.areConnected(area, other)) }
        }
    }
}
