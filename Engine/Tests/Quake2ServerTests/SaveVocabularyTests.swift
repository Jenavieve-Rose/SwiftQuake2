// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Commands
import Quake2Foundation
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// A saved game of version 1 stays readable: the names in it are pinned by files that an earlier program wrote.
///
/// The level has an entity of every class of id's game but most monsters, and comes from a made-up room without retail data. If a test
/// here fails because something in the state has another name or shape, the format needs a new version, and players'
/// games need a way across. `SWIFTQUAKE2_WRITE=1` writes the files anew.
@Suite("The words of saved games")
@ServerActor
struct SaveVocabularyTests {
    /// The files of the fixture: the players', and the level's.
    private static let names = ["golden-server.q2save", "golden-room.q2level"]

    /// Returns where a file of the fixture is.
    ///
    /// - Parameter name: Its name.
    /// - Returns: The place.
    private static func place(of name: String) -> URL {
        URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Fixtures/\(name)")
    }

    /// The monsters of the room.
    ///
    /// All of them together would have more sounds than a level can.
    private static let monsters: [SpawnClass] = [.monsterBerserk, .monsterMedic, .monsterFlyer]

    /// Starts a room with an entity of every class but most monsters.
    ///
    /// - Returns: The room.
    /// - Throws: An error if the level doesn't start.
    private func fullRoom() async throws -> GameRoom {
        let entities = SpawnClass.allCases.filter { kind in
            let isOther = !kind.rawValue.hasPrefix("monster_") && kind != .worldspawn
            return isOther || Self.monsters.contains(kind)
        }.enumerated().map { index, kind in
            [
                "classname": kind.rawValue, "model": "*1", "targetname": "t\(index % 7)", "target": "t\(index % 5)",
                "origin": "\(16 + index % 3 * 16) 32 32", "noise": "world/drip", "map": "room",
            ]
        }
        let room = try await GameRoom(entities: entities)
        try room.enter()
        return room
    }

    /// Writes the fixture anew if the environment asks for it.
    ///
    /// - Throws: An error if the game can't be saved.
    private func writeIfAsked() async throws {
        guard ProcessInfo.processInfo.environment["SWIFTQUAKE2_WRITE"] == "1" else { return }
        let room = try await fullRoom()
        try await room.run(frames: 2)
        try room.server.keepLevel()
        try room.server.writeServerFile(isAutosave: false)
        for (name, file) in zip(Self.names, ["server.q2save", "room.q2level"]) {
            try Data(contentsOf: room.folder.location("own/baseq2/save/current/\(file)")).write(
                to: Self.place(of: name))
        }
    }

    @Test("A game that an earlier program saved is loaded and goes on")
    func golden() async throws {
        try await writeIfAsked()
        let room = try await GameRoom(entities: [GameRoom.start()])
        for (name, file) in zip(Self.names, ["server.q2save", "room.q2level"]) {
            let bytes = Array(try Data(contentsOf: Self.place(of: name)))
            try room.folder.write(bytes, to: "own/baseq2/save/old/\(file)")
        }
        _ = room.console
        try await room.server.run(.load, CommandLine("load old"))
        #expect(!room.console.contains("Couldn't"))
        for kind in ["func_timer", "monster_berserk", "target_laser", "misc_viper"] {
            #expect(room.entity(ofClass: kind) != nil, "\(kind)")
        }
        try await room.run(frames: 20)
    }

    /// Checks that some actions come back from a file.
    ///
    /// - Parameter actions: The actions.
    /// - Throws: An error if they can't be written or read.
    private func check<Action: Codable & Equatable>(_ actions: [Action]) throws {
        let bytes = try SaveFile.bytes(of: actions, game: "")
        #expect(try SaveFile.value([Action].self, in: bytes, game: "") == actions)
    }

    @Test("Every action has its name in a file, and is found by it")
    func actions() throws {
        try check(HandlerTests.uses)
        try check(HandlerTests.thoughts)
        try check(HandlerTests.touches)
        try check(HandlerTests.endings)
        let encoder = JSONEncoder()
        #expect(String(decoding: try encoder.encode(UseAction.changeLevel), as: UTF8.self) == #"{"changeLevel":{}}"#)
        let step = String(decoding: try encoder.encode(ThinkAction.monsterStart(.walks)), as: UTF8.self)
        #expect(step == #"{"monsterStart":{"_0":{"walks":{}}}}"#)
    }
}
