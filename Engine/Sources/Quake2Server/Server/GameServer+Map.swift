// SPDX-License-Identifier: GPL-2.0-or-later
// SV_Map of id's server/sv_init.c, and SV_Map_f, SV_GameMap_f and SV_DemoMap_f of sv_ccmds.c.
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// What the operator or the game wrote after `map`, taken apart.
///
/// The full form is `*level$place+next`: a star for the start of a new unit, the level, the place where the players
/// arrive, and what follows after a film.
///
/// ```swift
/// let map = MapString("*ntro.cin+base1$start")
/// map.level       // "ntro.cin"
/// map.nextLevel   // "base1$start"
/// ```
struct MapString: Sendable, Hashable {
    /// The most characters, and the most in the name of the map's file (bug B-6.3).
    private static let limit = 63

    /// The level: a map, or a file that ends in `.cin`, `.dm2` or `.pcx`.
    let level: String

    /// The place where the players arrive, or an empty string for the usual one.
    let spawnPoint: String

    /// What comes after the level, or `nil`.
    let nextLevel: String?

    /// What kind of level it is.
    let phase: ServerPhase

    /// Whether the text and the name of the map's file fit into id's buffers.
    let fits: Bool

    /// Takes a text apart.
    ///
    /// - Parameter text: The text after the command.
    init(_ text: String) {
        let parts = text.split(separator: "+", maxSplits: 1, omittingEmptySubsequences: false)
        nextLevel = parts.count > 1 ? String(parts[1]) : nil
        let halves = (parts.first ?? "").split(separator: "$", maxSplits: 1, omittingEmptySubsequences: false)
        spawnPoint = halves.count > 1 ? String(halves[1]) : ""
        let name = halves.first ?? ""
        level = String(name.first == "*" ? name.dropFirst() : name)
        let kinds: [(suffix: String, phase: ServerPhase)] = [
            (".cin", .cinematic), (".dm2", .demo), (".pcx", .picture),
        ]
        let level = level
        phase = kinds.first { level.utf8.count > 4 && level.hasSuffix($0.suffix) }?.phase ?? .playing
        fits = text.unicodeScalars.count <= Self.limit && "maps/\(level).bsp".unicodeScalars.count <= Self.limit
    }
}

extension GameServer {
    /// Goes to another level (`SV_Map`).
    ///
    /// - Parameters:
    ///   - text: The level, as ``MapString`` describes it. If it is too long, only a message comes (bug B-6.3).
    ///   - isAttractLoop: `true` if only this Mac may join, to watch.
    ///   - isLoad: `true` if a saved game is loaded, whose players are there already.
    /// - Throws: `EngineError` if the level can't be played.
    func changeLevel(
        to text: String, isAttractLoop: Bool, isLoad: Bool = false
    ) async throws(EngineError) {
        let map = MapString(text)
        guard map.fits else {
            engine.log("The name of the map is too long.\n")
            return
        }
        guard text.isMapCommand else {
            engine.log("The name of the map is refused, because it could run commands.\n")
            return
        }
        if engine.phase == .dead, !isLoad { try startNewGame() }
        self.isAttractLoop = isAttractLoop
        engine.variables.set("nextserver", to: map.nextLevel.map { "gamemap \"\($0)\"" } ?? "")
        if engine.variables[ServerVariables.cooperative], map.level.isEqualIgnoringASCIICase(to: "victory.pcx") {
            engine.variables.set("nextserver", to: "gamemap \"*base1\"")
        }
        ask(.showLoading)
        broadcastCommand("changing\n")
        if map.phase == .playing { try await sendClientMessages() }
        try startLevel(map.level, spawnPoint: map.spawnPoint, as: map.phase, isLoad: isLoad)
        if map.phase == .playing { ask(.deferCommands) }
        broadcastCommand("reconnect\n")
    }

    /// Lets every player's console run a command (`SV_BroadcastCommand`).
    ///
    /// - Parameter text: The command, with its new line.
    private func broadcastCommand(_ text: String) {
        guard engine.phase != .dead else { return }
        engine.send(.commands(text), to: .everyone, isReliable: true)
    }

    /// Goes to a map as if the game had only just begun (`SV_Map_f`).
    ///
    /// The words are looked at before the running level stops (bug B-6.14).
    ///
    /// - Parameter line: The command.
    /// - Throws: `EngineError` if the level can't be played.
    func runMapCommand(_ line: CommandLine) async throws(EngineError) {
        guard line.arguments.count == 2 else {
            engine.log("USAGE: map <map>\n")
            return
        }
        let name = line[1]
        if !name.contains("."), MapString(name).fits, files.file(named: "maps/\(name).bsp") == nil {
            engine.log("Can't find maps/\(name).bsp\n")
            return
        }
        guard MapString(name).fits else {
            engine.log("The name of the map is too long.\n")
            return
        }
        engine.phase = .dead
        wipe(SaveName.current)
        try await runGameMapCommand(line)
    }

    /// Goes to the next map of a game (`SV_GameMap_f`).
    ///
    /// The level that the players leave is kept, so that they can come back to it. A star in front of the map starts a
    /// new unit, and then all levels kept so far go. Once the new level runs, the server saves by itself.
    ///
    /// - Parameter line: The command.
    /// - Throws: `EngineError` if the level can't be played.
    func runGameMapCommand(_ line: CommandLine) async throws(EngineError) {
        guard line.arguments.count == 2 else {
            engine.log("USAGE: gamemap <map>\n")
            return
        }
        engine.logForDevelopers("SV_GameMap(\(line[1]))\n")
        if line[1].hasPrefix("*") {
            wipe(SaveName.current)
        } else if engine.phase == .playing {
            keepLevelForReturn()
        }
        try await changeLevel(to: line[1], isAttractLoop: false)
        mapCommand = line[1]
        autosave()
    }
}
