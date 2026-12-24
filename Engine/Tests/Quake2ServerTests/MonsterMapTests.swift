// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2TestSupport
import Testing

@testable import Quake2Server

/// The comparisons that Phase 7 put off until the monsters were there (design doc, D-24).
@Suite("Retail maps with their monsters", .tags(.retailData, .parity), .enabled(if: RetailData.isAvailable))
@ServerActor
struct MonsterMapTests {
    @Test("T7.1: every map with its monsters as it begins", .tags(.long), arguments: RetailGameTests.maps())
    func everyMap(map: String) async throws { try await RetailComparison.levels(of: map, withMonsters: true) }

    @Test("T7.2: a player disturbs every map with its monsters", .tags(.long), arguments: RetailGameTests.maps())
    func everyDeed(map: String) async throws { try await RetailComparison.deeds(on: map, withMonsters: true) }

    @Test("T7.3: 1,000 frames with monsters", arguments: ["base1", "fact1", "jail1"])
    func frames(map: String) async throws { try await RetailComparison.frames(on: map, withMonsters: true) }
}
