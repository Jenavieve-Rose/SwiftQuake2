// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Server

/// The game on id's maps, without monsters and the players' own frames (design doc, D-24).
@Suite("The game on retail maps", .tags(.retailData, .parity), .enabled(if: RetailData.isAvailable))
@ServerActor
struct RetailGameTests {
    /// The maps of a capture.
    ///
    /// With `SWIFTQUAKE2_PART=2/4` only the second of every four maps, so that several processes can share them.
    ///
    /// - Returns: Their names, or none if there is no capture yet.
    nonisolated private static func maps() -> [String] {
        let rows = (try? Fixture(named: "reference-levels.tsv").rows) ?? []
        let names = Set(rows.map { $0[0] }).sorted()
        let part = ProcessInfo.processInfo.environment["SWIFTQUAKE2_PART"]?.split(separator: "/").compactMap { Int($0) }
        guard let part, part.count == 2, part[1] > 0 else { return names }
        return names.enumerated().filter { $0.offset % part[1] == part[0] - 1 }.map(\.element)
    }

    @Test("T7.1: base1 as it begins at each skill and in each mode, bit for bit")
    func firstMap() async throws { try await compareLevels(of: "base1") }

    @Test("T7.1: every map as it begins, bit for bit", .tags(.long), arguments: maps())
    func everyMap(map: String) async throws { try await compareLevels(of: map) }

    @Test("T7.2: a player uses, touches and hurts what is in base1, bit for bit")
    func firstDeeds() async throws { try await compareDeeds(on: "base1") }

    @Test("T7.2: a player uses, touches and hurts what is in every map, bit for bit", .tags(.long), arguments: maps())
    func everyDeed(map: String) async throws { try await compareDeeds(on: map) }

    @Test("T7.2: rooms with every class and keys drawn by a seed, bit for bit", arguments: 0..<24)
    func rooms(index: Int) async throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Fixtures/rooms.txt")
        let text = try String(contentsOf: file, encoding: .utf8)
        let parts = "\n\(text)".components(separatedBy: "\nroom ").dropFirst()
        #expect(parts.count == 24)
        let part = parts[parts.startIndex + index]
        let end = try #require(part.firstIndex(of: "\n"))
        let words = part[..<end].split(separator: " ")
        let mode = try #require(Int(words[1]))
        let game = try await RetailGame("base1", mode: mode, text: String(part[end...]))
        let rows = try Fixture(named: "reference-rooms.tsv").rows.filter { $0[0] == words[0] }
        try await compareDeeds(in: game, named: String(words[0]), seed: UInt64(0x7200 + index), with: rows)
    }

    @Test("T7.3: 1,000 frames, bit for bit", arguments: ["base1", "fact1", "jail1"])
    func frames(map: String) async throws {
        let rows = try Fixture(named: "reference-frames-\(map).tsv").rows
        #expect(rows.count == 1000)
        let game = try await RetailGame(map, mode: 1)
        try await game.startRecording()
        var listing = ""
        defer { RetailGame.save(listing, as: "frames-\(map)") }
        for (index, row) in rows.enumerated() {
            let sent = try await game.runFrame()
            var reader = GameStateReader(label: "\(map)/\(index + 1)", isListing: RetailGame.isListing)
            let world = game.world
            reader.read(world, in: game.server.engine)
            reader.readSent(sent)
            listing += reader.listing ?? ""
            let columns = [
                "\(index + 1)", "\(game.server.engine.entityCount)", "\(reader.usedCount)",
                "\(world.random.callCount)", reader.digest.text,
            ]
            if !RetailGame.isListing { try #require(columns == row, "frame \(index + 1)") }
        }
    }

    @Test("T7.4: 3,000 seeded hits in each mode, bit for bit", arguments: 0..<6)
    func hits(rule: Int) async throws {
        let row = try Fixture(named: "reference-hits.tsv").rows[rule]
        let mode = try #require(Int(row[0]))
        let rules = try #require(Int(row[1]))
        let game = try await RetailGame("base1", mode: mode, rules: rules, text: Self.emptyMap)
        var targets = (monster: EntityNumber.world, thing: EntityNumber.world)
        try game.change { world, engine in world.beginScript(at: Self.floor, in: &engine) }
        try await game.startRecording()
        try game.change { world, engine in targets = try world.placeTargets(in: &engine) }
        var generator = SeededGenerator(seed: UInt64(0x7400 + rule))
        var reader = GameStateReader(isListing: RetailGame.isListing)
        defer { RetailGame.save(reader.listing, as: "hits-\(rule)") }
        for count in 1...3000 {
            let hit = ScriptedHit(using: &generator)
            try game.change { world, engine in try world.deal(hit, to: targets, in: &engine) }
            reader.label = "\(row[0]).\(row[1])/\(count)"
            reader.read(game.world, in: game.server.engine)
            guard count % 10 == 0 else { continue }
            reader.label += "."
            try await game.addFrame(to: &reader)
        }
        #expect(reader.digest.text == row[3])
    }

    @Test("T7.5: every item in each mode, for a player with nothing, a little and everything", arguments: 0..<27)
    func items(run: Int) async throws {
        let row = try Fixture(named: "reference-items.tsv").rows[run]
        let mode = try #require(Int(row[0]))
        let rules = try #require(Int(row[1]))
        let fill = try #require(Int32(row[2]))
        let game = try await RetailGame("base1", mode: mode, rules: rules, text: Self.emptyMap)
        try game.change { world, engine in world.beginScript(at: Self.floor, in: &engine) }
        try await game.startRecording()
        var reader = GameStateReader(isListing: RetailGame.isListing)
        defer { RetailGame.save(reader.listing, as: "items-\(run)") }
        var entity = EntityNumber.world
        for item in 1..<(game.world.items.indices.count + 5) {
            for step in 0..<5 {
                try game.change { world, engine in
                    try world.handle(item: item, fill: fill, step: step, entity: &entity, in: &engine)
                }
                reader.label = "\(row[0]).\(row[1]).\(fill)/\(item).\(step)"
                try await game.addFrame(to: &reader)
                reader.label += "."
                try await game.addFrame(to: &reader)
            }
        }
        #expect(["\(game.world.random.callCount)", reader.digest.text] == Array(row[3...]))
    }

    /// The text of a map without entities.
    private static let emptyMap = "{\n\"classname\" \"worldspawn\"\n}\n"

    /// A place on the floor of that map.
    private static let floor = SIMD3<Float>(-392, 840, -104)

    /// Starts a map in every mode, and compares all that the game knows.
    ///
    /// - Parameter map: The map's name.
    /// - Throws: An error if the map doesn't start.
    private func compareLevels(of map: String) async throws {
        let rows = try Fixture(named: "reference-levels.tsv").rows.filter { $0[0] == map }
        #expect(rows.count == 5)
        var listing = ""
        for (mode, row) in rows.enumerated() {
            let game = try await RetailGame(map, mode: mode)
            var reader = GameStateReader(label: "\(map)/\(mode)", isListing: RetailGame.isListing)
            let world = game.world
            reader.read(world, in: game.server.engine)
            reader.readConfigStrings(of: game.server.engine)
            listing += reader.listing ?? ""
            let columns = [
                map, "\(mode)", "\(game.server.engine.entityCount)", "\(reader.usedCount)",
                "\(world.random.callCount)", reader.digest.text,
            ]
            #expect(columns == row)
        }
        RetailGame.save(listing, as: "levels-\(map)")
    }

    /// Compares what a player does in a map.
    ///
    /// - Parameter map: The map's name.
    /// - Throws: An error if the level ends.
    private func compareDeeds(on map: String) async throws {
        let rows = try Fixture(named: "reference-deeds.tsv").rows.filter { $0[0] == map }
        let game = try await RetailGame(map, mode: map.hasPrefix("q2dm") ? 4 : 1)
        try await compareDeeds(in: game, named: map, seed: 0x7100, with: rows)
    }

    /// Puts a player into a level, who does something to three entities in each frame.
    ///
    /// - Parameters:
    ///   - game: The game with the level.
    ///   - map: The name in the capture.
    ///   - seed: What the deeds are drawn from.
    ///   - rows: The capture, a row for each hundred frames.
    /// - Throws: An error if the level ends.
    private func compareDeeds(
        in game: RetailGame, named map: String, seed: UInt64, with rows: [[String]]
    ) async throws {
        #expect(rows.count == 5)
        try game.change { world, engine in world.beginScript(at: nil, in: &engine) }
        try await game.startRecording()
        var generator = SeededGenerator(seed: seed)
        var listing = ""
        defer { RetailGame.save(listing, as: "deeds-\(map)") }
        for row in rows {
            let last = try #require(Int(row[1]))
            var reader = GameStateReader(isListing: RetailGame.isListing)
            for frame in (last - 99)...last {
                for _ in 0..<3 {
                    let entity = generator.number(below: game.server.engine.entityCount)
                    let deed = try #require(ScriptedDeed(rawValue: generator.number(below: 3)))
                    let isNear = generator.number(below: 2) == 1
                    try game.change { world, engine in
                        try world.perform(deed, on: entity, isNear: isNear, in: &engine)
                    }
                }
                reader.label = "\(map)/\(frame)"
                try await game.addFrame(to: &reader)
            }
            listing += reader.listing ?? ""
            let slots = "\(game.server.engine.entityCount)"
            let columns = [map, "\(last)", slots, "\(game.world.random.callCount)", reader.digest.text]
            if !RetailGame.isListing { try #require(columns == row) }
        }
    }
}
