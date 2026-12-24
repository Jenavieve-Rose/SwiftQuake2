// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// The comparisons of whole maps with `refgame`, without monsters for Phase 7 and with them for Phase 9.
///
/// ```swift
/// try await RetailComparison.levels(of: "base1", withMonsters: true)
/// ```
@ServerActor
enum RetailComparison {
    /// Returns the name of a capture.
    ///
    /// - Parameters:
    ///   - name: What it holds.
    ///   - withMonsters: Whether the maps had their monsters.
    /// - Returns: The file's name.
    private static func fixture(_ name: String, _ withMonsters: Bool) -> String {
        "reference-\(withMonsters ? "monster-" : "")\(name).tsv"
    }

    /// Compares every value after each of 1,000 frames that nobody disturbs.
    ///
    /// - Parameters:
    ///   - map: The map's name.
    ///   - withMonsters: Whether the map has its monsters.
    /// - Throws: An error if the level ends or a frame differs.
    static func frames(on map: String, withMonsters: Bool = false) async throws {
        let rows = try Fixture(named: fixture("frames-\(map)", withMonsters)).rows
        #expect(rows.count == 1000)
        let game = try await RetailGame(map, mode: 1, hasMonsters: withMonsters)
        try await game.startRecording()
        var listing = ""
        defer { RetailGame.save(listing, as: "frames-\(map)") }
        for (index, row) in rows.enumerated() {
            let sent = try await game.runFrame()
            var reader = GameStateReader(
                label: "\(map)/\(index + 1)", isListing: RetailGame.isListing, tellsMonsters: withMonsters)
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

    /// Starts a map in every mode, and compares all that the game knows.
    ///
    /// - Parameters:
    ///   - map: The map's name.
    ///   - withMonsters: Whether the map has its monsters.
    /// - Throws: An error if the map doesn't start.
    static func levels(of map: String, withMonsters: Bool = false) async throws {
        let rows = try Fixture(named: fixture("levels", withMonsters)).rows.filter { $0[0] == map }
        #expect(rows.count == 5)
        var listing = ""
        for (mode, row) in rows.enumerated() {
            let game = try await RetailGame(map, mode: mode, hasMonsters: withMonsters)
            var reader = GameStateReader(
                label: "\(map)/\(mode)", isListing: RetailGame.isListing, tellsMonsters: withMonsters)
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
    /// - Parameters:
    ///   - map: The map's name.
    ///   - withMonsters: Whether the map has its monsters.
    /// - Throws: An error if the level ends.
    static func deeds(on map: String, withMonsters: Bool = false) async throws {
        let rows = try Fixture(named: fixture("deeds", withMonsters)).rows.filter { $0[0] == map }
        let game = try await RetailGame(map, mode: map.hasPrefix("q2dm") ? 4 : 1, hasMonsters: withMonsters)
        try await deeds(in: game, named: map, seed: 0x7100, with: rows)
    }

    /// Puts a player into a level, who does something to three entities in each frame.
    ///
    /// - Parameters:
    ///   - game: The game with the level.
    ///   - map: The name in the capture.
    ///   - seed: What the deeds are drawn from.
    ///   - rows: The capture, a row for each hundred frames.
    /// - Throws: An error if the level ends.
    static func deeds(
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
            var reader = GameStateReader(
                isListing: RetailGame.isListing, tellsMonsters: game.world.hasMonsters)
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
