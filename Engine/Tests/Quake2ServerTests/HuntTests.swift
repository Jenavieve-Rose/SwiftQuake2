// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2TestSupport
import Testing

@testable import Quake2Server

/// The game's monsters against id's, with every value that the game keeps.
///
/// `SWIFTQUAKE2_ROUND` picks the rounds of the arena whose names begin with one of its words, and
/// `SWIFTQUAKE2_PART=2/6` gives a process its share of the arena.
@Suite("The game with its monsters", .tags(.retailData, .parity), .enabled(if: RetailData.isAvailable))
@ServerActor
struct HuntTests {
    /// The rounds of the arena, or those that `SWIFTQUAKE2_ROUND` picks: a word with a `!` is a whole name.
    nonisolated private static let arena: [HuntedRun] = {
        let all = (try? HuntedRun.rounds(of: "arena.txt", kind: .arena, seed: 0x9100)) ?? []
        let part = ProcessInfo.processInfo.environment["SWIFTQUAKE2_PART"]?.split(separator: "/").compactMap { Int($0) }
        let rounds = all.enumerated().filter { index, _ in
            guard let part, part.count == 2, part[1] > 0 else { return true }
            return index % part[1] == part[0] - 1
        }.map(\.element)
        guard let chosen = ProcessInfo.processInfo.environment["SWIFTQUAKE2_ROUND"] else { return rounds }
        let names = chosen.split(separator: " ")
        return rounds.filter { round in names.contains { (round.name + "!").hasPrefix($0) } }
    }()

    @Test("T9.1: each monster against a player, bit for bit", arguments: arena)
    func round(_ run: HuntedRun) async throws {
        let rows = try Fixture(named: "reference-arena.tsv").rows.filter { $0[0] == run.name }
        try await compare(run, with: rows)
    }

    /// The runs that `refplay` makes on retail maps, or those whose names `SWIFTQUAKE2_ROUND` has.
    nonisolated private static let hunts = picked([
        HuntedRun(name: "fact1", map: "fact1", skill: 1, steps: 6000, seed: 0x9210, kind: .hunt),
        HuntedRun(name: "jail5", map: "jail5", skill: 2, steps: 6000, seed: 0x9220, kind: .hunt),
        HuntedRun(name: "city2", map: "city2", skill: 3, steps: 6000, seed: 0x9230, kind: .hunt),
        HuntedRun(name: "lab", map: "lab", skill: 0, steps: 6000, seed: 0x9240, kind: .hunt),
        HuntedRun(name: "strike", map: "strike", skill: 1, steps: 6000, seed: 0x9250, kind: .hunt),
        HuntedRun(name: "tour", map: "base1", skill: 1, steps: 4400, seed: 0x9600, kind: .tour),
    ])

    /// The battles between monsters.
    nonisolated private static let brawls = picked(
        (try? HuntedRun.rounds(of: "brawl.txt", kind: .brawl, seed: 0x9300)) ?? [])

    /// Returns the runs whose names `SWIFTQUAKE2_ROUND` has, or all without it.
    ///
    /// - Parameter runs: The runs.
    /// - Returns: Those to play.
    nonisolated private static func picked(_ runs: [HuntedRun]) -> [HuntedRun] {
        guard let chosen = ProcessInfo.processInfo.environment["SWIFTQUAKE2_ROUND"] else { return runs }
        return runs.filter { chosen.split(separator: " ").contains(Substring($0.name)) }
    }

    @Test("T9.3: monsters against each other, and a medic who revives them", arguments: brawls)
    func brawl(_ run: HuntedRun) async throws {
        try await compare(run, with: try Fixture(named: "reference-brawl-\(run.name).tsv").rows)
    }

    @Test("T9.2, T9.6: a player hunts through retail maps, and tours a unit", arguments: hunts)
    func hunt(_ run: HuntedRun) async throws {
        try await compare(run, with: try Fixture(named: "reference-hunted-\(run.name).tsv").rows)
    }

    /// Returns fifty steps of a run, drawn by a seed.
    ///
    /// - Parameter run: The run.
    /// - Returns: The steps.
    private static func moments(of run: HuntedRun) -> Set<Int> {
        var generator = SeededGenerator(seed: 0x9400)
        var steps: Set<Int> = []
        while steps.count < 50 { steps.insert(41 + generator.number(below: run.steps - 41)) }
        return steps
    }

    @Test("T9.4: a run that is saved and loaded 50 times goes on as id's does without", arguments: hunts.prefix(5))
    func saves(_ run: HuntedRun) async throws {
        var run = run
        run.saves = Self.moments(of: run)
        try await compare(run, with: try Fixture(named: "reference-hunted-\(run.name).tsv").rows)
    }

    /// Compares a run with the reference's rows.
    ///
    /// - Parameters:
    ///   - run: The run.
    ///   - rows: The rows.
    /// - Throws: An error if the run fails or differs.
    private func compare(_ run: HuntedRun, with rows: [[String]]) async throws {
        var player = run
        #expect(rows.count == run.steps / 100)
        try await player.play { index, row in
            if PacketListing.shared == nil { try #require(row == rows[index]) }
        }
    }
}
