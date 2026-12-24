// SPDX-License-Identifier: GPL-2.0-or-later
// SV_WipeSavegame, SV_CopySaveGame, SV_WriteLevelFile, SV_ReadLevelFile and SV_WriteServerFile of id's
// server/sv_ccmds.c, and SV_CheckForSavegame of sv_init.c.
import Foundation
import Quake2Collision
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Game

/// The names of the folders and files of saved games.
///
/// Only names that end as these do are ever removed, so other files in the folders are safe.
enum SaveName {
    /// The folder of the game that runs.
    static let current = "current"

    /// The folder of the game that the server saves by itself.
    static let autosave = "save0"

    /// The file with the players and settings.
    static let server = "server.q2save"

    /// The end of the name of a level's file.
    static let levelSuffix = ".q2level"

    /// The end of the name of a file that isn't complete yet.
    static let unfinishedSuffix = ".new"

    /// Returns whether a file is part of a saved game.
    ///
    /// - Parameter name: The file's name.
    /// - Returns: `true` if it is.
    static func isOwn(_ name: String) -> Bool {
        name == server || name.hasSuffix(levelSuffix) || name.hasSuffix(unfinishedSuffix)
    }
}

extension GameServer {
    // MARK: Files

    /// Writes one file of a saved game.
    ///
    /// - Parameters:
    ///   - value: What to keep.
    ///   - file: The file's name.
    ///   - save: The folder's name.
    /// - Throws: ``SaveFileError`` if it can't be written.
    func write(_ value: some Encodable, to file: String, of save: String) throws(SaveFileError) {
        guard let location = files.folders.writable else { return }
        do {
            let bytes = try SaveFile.bytes(of: value, game: files.game.folderName)
            try location.write(bytes, to: try WritablePath.save(named: save, file: file, in: files.game))
        } catch {
            throw .disk("\(error)")
        }
    }

    /// Reads one file of a saved game.
    ///
    /// - Parameters:
    ///   - type: The type of what it holds.
    ///   - file: The file's name.
    ///   - save: The folder's name.
    /// - Returns: What it holds, or `nil` if there is no such file.
    /// - Throws: ``SaveFileError`` if it can't be used.
    func read<Value: Decodable>(
        _ type: Value.Type, from file: String, of save: String
    ) throws(SaveFileError) -> Value? {
        guard let location = files.folders.writable else { return nil }
        let bytes: [UInt8]?
        do throws(WriteError) {
            bytes = try location.contents(of: try WritablePath.save(named: save, file: file, in: files.game))
        } catch .unsafePath {
            return nil
        } catch {
            throw .disk("\(error)")
        }
        guard let bytes else { return nil }
        return try SaveFile.value(type, in: bytes, game: files.game.folderName)
    }

    /// Returns the names of a saved game's files.
    ///
    /// - Parameter save: The folder's name.
    /// - Returns: The names, or none if there is no such folder.
    /// - Throws: `WriteError` if the folder can't be read.
    func fileNames(of save: String) throws(WriteError) -> [String] {
        guard let location = files.folders.writable else { return [] }
        return try location.names(in: try .saveFolder(named: save, in: files.game)).filter(SaveName.isOwn)
    }

    /// Removes a saved game's files (`SV_WipeSavegame`).
    ///
    /// - Parameter save: The folder's name.
    func wipe(_ save: String) {
        guard let location = files.folders.writable else { return }
        do throws(WriteError) {
            for name in try fileNames(of: save) {
                try location.remove(try .save(named: save, file: name, in: files.game))
            }
        } catch {
            engine.log("\(error)\n")
        }
    }

    /// Copies a saved game over another (`SV_CopySaveGame`).
    ///
    /// The old files go only once all new ones are written, so a full disk costs nothing that was saved before.
    ///
    /// - Parameters:
    ///   - source: The folder to copy from.
    ///   - target: The folder to copy to.
    /// - Throws: `WriteError` if a file can't be read or written.
    func copySave(_ source: String, to target: String) throws(WriteError) {
        guard source != target, let location = files.folders.writable else { return }
        let names = try fileNames(of: source).filter { !$0.hasSuffix(SaveName.unfinishedSuffix) }
        for name in names {
            guard let bytes = try location.contents(of: try .save(named: source, file: name, in: files.game)) else {
                continue
            }
            let unfinished = name + SaveName.unfinishedSuffix
            try location.write(bytes, to: try .save(named: target, file: unfinished, in: files.game))
        }
        for name in try fileNames(of: target) where !name.hasSuffix(SaveName.unfinishedSuffix) {
            try location.remove(try .save(named: target, file: name, in: files.game))
        }
        for name in names {
            let unfinished = try WritablePath.save(
                named: target, file: name + SaveName.unfinishedSuffix, in: files.game)
            try location.move(unfinished, to: try .save(named: target, file: name, in: files.game))
        }
    }

    // MARK: The level

    /// Keeps the level that runs in the folder `current` (`SV_WriteLevelFile`).
    ///
    /// - Throws: ``SaveFileError`` if it can't be written.
    func keepLevel() throws(SaveFileError) {
        guard files.folders.writable != nil, let game else { return }
        let level = game.savedLevel(in: &engine)
        let saved = SavedMap<Game>(
            texts: engine.configStrings, doors: Data(engine.areas.savedState), level: level)
        try write(saved, to: levelName + SaveName.levelSuffix, of: SaveName.current)
    }

    /// Keeps the level that the players leave, for the case that they come back (from `SV_GameMap_f`).
    ///
    /// The players themselves are left out, so that on their return they come in at the start and not where they
    /// left.
    func keepLevelForReturn() {
        guard !engine.variables[ServerVariables.deathmatch] else { return }
        let players = engine.clients.map(\.entity)
        let wereInUse = players.map { engine[$0].isInUse }
        for player in players { engine[player].isInUse = false }
        do throws(SaveFileError) {
            try keepLevel()
        } catch {
            engine.log("Couldn't keep \(levelName): \(error)\n")
        }
        for (player, wasInUse) in zip(players, wereInUse) { engine[player].isInUse = wasInUse }
    }

    /// Puts the level back as it was, if the folder `current` has it (`SV_CheckForSavegame`).
    ///
    /// When the players return from another level, ten seconds pass before they come in.
    ///
    /// - Parameter isLoad: `true` if a saved game is loaded.
    /// - Throws: `EngineError` if the level can't go on.
    func takeUpLevel(isLoad: Bool) throws(EngineError) {
        guard engine.variables["sv_noreload"]?.value == 0, !engine.variables[ServerVariables.deathmatch] else {
            return
        }
        let saved: SavedMap<Game>?
        do throws(SaveFileError) {
            saved = try read(SavedMap<Game>.self, from: levelName + SaveName.levelSuffix, of: SaveName.current)
        } catch {
            engine.log("Couldn't take up \(levelName): \(error)\n")
            return
        }
        guard let saved, let game else { return }
        guard game.accepts(saved.level, with: nil) else {
            engine.log("Couldn't take up \(levelName): \(SaveFileError.damaged)\n")
            return
        }
        do throws(MalformedDataError) {
            try engine.areas.restore(from: Array(saved.doors), name: levelName)
        } catch {
            engine.log("\(error)\n")
            return
        }
        engine.configStrings = saved.texts
        try callGame { (game, engine) throws(EngineError) in
            game.restore(saved.level, isReturn: !isLoad, in: &engine)
        }
        guard !isLoad else { return }
        let phase = engine.phase
        engine.phase = .loading
        for _ in 0..<100 { try callGame { (game, engine) throws(EngineError) in try game.runFrame(in: &engine) } }
        engine.phase = phase
    }
}
