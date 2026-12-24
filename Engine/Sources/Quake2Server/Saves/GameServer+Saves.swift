// SPDX-License-Identifier: GPL-2.0-or-later
// SV_Savegame_f, SV_Loadgame_f, SV_WriteServerFile and SV_ReadServerFile of id's server/sv_ccmds.c.
import Foundation
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Game
import Quake2Networking

extension GameServer {
    /// Saves the game (`SV_Savegame_f`).
    ///
    /// id's code said "Bad savedir." of a name that leads elsewhere, and then wrote there (bug B-9.18).
    ///
    /// - Parameter line: The command, with the name of the folder.
    func saveGame(_ line: CommandLine) {
        guard engine.phase == .playing else { return engine.log("You must be in a game to save.\n") }
        guard line.arguments.count == 2 else { return engine.log("USAGE: savegame <directory>\n") }
        guard !engine.variables[ServerVariables.deathmatch] else {
            return engine.log("Can't savegame in a deathmatch\n")
        }
        let name = line[1]
        guard name.lowercased() != SaveName.current else { return engine.log("Can't save to 'current'\n") }
        if engine.clients.count == 1, let player = engine[player: engine.clients[0].entity],
            player.state.statistics[1] <= 0
        {
            return engine.log("\nCan't savegame while dead!\n")
        }
        guard isSaveName(name) else { return engine.log("Bad savedir.\n") }
        guard files.folders.writable != nil else { return engine.log("There is no folder for saved games.\n") }
        engine.log("Saving game...\n")
        do {
            try keepLevel()
            try writeServerFile(isAutosave: false)
            try copySave(SaveName.current, to: name)
            engine.log("Done.\n")
        } catch {
            engine.log("Couldn't save the game: \(error)\n")
        }
    }

    /// Goes on with a saved game (`SV_Loadgame_f`).
    ///
    /// Every file is read and checked first. If one can't be used, a message says why, and the game that runs goes on
    /// (bug B-9.20).
    ///
    /// - Parameter line: The command, with the name of the folder.
    /// - Throws: `EngineError` if the level can't be played.
    func loadGame(_ line: CommandLine) async throws(EngineError) {
        guard line.arguments.count == 2 else { return engine.log("USAGE: loadgame <directory>\n") }
        engine.log("Loading game...\n")
        let name = line[1]
        guard isSaveName(name) else { return engine.log("Bad savedir.\n") }
        let saved: SavedServer<Game>
        do {
            guard let found = try read(SavedServer<Game>.self, from: SaveName.server, of: name) else {
                return engine.log("No such savegame: \(name)\n")
            }
            saved = found
            try check(saved, in: name)
            try copySave(name, to: SaveName.current)
        } catch {
            return engine.log("Couldn't load \(name): \(error)\n")
        }
        for (name, text) in saved.settings { engine.variables.forceSet(name, to: text) }
        try startNewGame()
        try callGame { (game, engine) throws(EngineError) in game.restore(saved.session, in: &engine) }
        mapCommand = saved.mapCommand
        engine.phase = .dead
        try await changeLevel(to: saved.mapCommand, isAttractLoop: false, isLoad: true)
    }

    /// Checks everything in a saved game.
    ///
    /// - Parameters:
    ///   - saved: Its first file.
    ///   - name: The folder's name.
    /// - Throws: ``SaveFileError`` if a file can't be used, or `WriteError` if one can't be read.
    private func check(_ saved: SavedServer<Game>, in name: String) throws {
        let fresh = makeGame()
        let settings = saved.settings.mapValues { Double(cText: $0) }
        let limit = Self.playerLimit(
            wanted: Int32(truncatingLikeX86: settings["maxclients"] ?? 1),
            isDeathmatch: false, isCooperative: settings["coop"] ?? 0 != 0)
        guard saved.isSafe, settings["deathmatch"] ?? 0 == 0, fresh.accepts(saved.session, playerCount: limit) else {
            throw SaveFileError.damaged
        }
        let map = MapString(saved.mapCommand)
        if map.phase == .playing, files.file(named: "maps/\(map.level).bsp") == nil {
            throw SaveFileError.disk("there is no map \(map.level)")
        }
        for file in try fileNames(of: name) where file.hasSuffix(SaveName.levelSuffix) {
            guard let level = try read(SavedMap<Game>.self, from: file, of: name) else { continue }
            guard fresh.accepts(level.level, with: saved.session) else { throw SaveFileError.damaged }
        }
    }

    /// Returns whether a folder of saved games can have a name.
    ///
    /// - Parameter name: The name that was typed.
    /// - Returns: `true` if it can.
    private func isSaveName(_ name: String) -> Bool {
        !name.contains("..") && (try? WritablePath.saveFolder(named: name, in: files.game)) != nil
    }

    /// Writes the file with the settings and the players (`SV_WriteServerFile`).
    ///
    /// - Parameter isAutosave: `true` if the server saves by itself, when the players come to a level.
    /// - Throws: ``SaveFileError`` if it can't be written.
    func writeServerFile(isAutosave: Bool) throws(SaveFileError) {
        guard files.folders.writable != nil, var game = game.take() else { return }
        let session = game.savedSession(isAutosave: isAutosave, in: &engine)
        self.game = game
        let settings = ServerVariables.savedNames.compactMap { name in
            engine.variables[name].map { (name, $0.text) }
        }
        let saved = SavedServer<Game>(
            title: engine.configStrings[.mapName], isAutosave: isAutosave, date: .now, mapCommand: mapCommand,
            settings: Dictionary(uniqueKeysWithValues: settings), session: session)
        try write(saved, to: SaveName.server, of: SaveName.current)
    }

    /// Saves by itself when the players have come to a level (the end of `SV_GameMap_f`).
    ///
    /// id's server did so in a deathmatch too, which nobody can load, and wrote over the autosave of a game for one
    /// (bug B-9.25).
    func autosave() {
        guard files.folders.writable != nil, !engine.variables[ServerVariables.isDedicated],
            !engine.variables[ServerVariables.deathmatch]
        else { return }
        do {
            try writeServerFile(isAutosave: true)
            try copySave(SaveName.current, to: SaveName.autosave)
        } catch {
            engine.log("Couldn't save the game: \(error)\n")
        }
    }
}
