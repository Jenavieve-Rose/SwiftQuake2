// SPDX-License-Identifier: GPL-2.0-or-later
import CryptoKit
import Foundation
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// Saved games from the command to the file and back, without retail data.
@Suite("Saved games")
@ServerActor
struct SaveTests {
    /// Starts a room with a player, a monster and something that can be hurt, and plays a little.
    ///
    /// - Parameter settings: Console variables that are set before.
    /// - Returns: The room.
    /// - Throws: An error if the level doesn't start.
    private func playedRoom(settings: [String: String] = [:]) async throws -> GameRoom {
        let room = try await GameRoom(
            entities: [
                GameRoom.start(), ["classname": "monster_berserk", "origin": "16 16 32", "targetname": "guard"],
            ],
            settings: settings, hasFloor: true)
        try room.enter()
        try await room.run(frames: 5)
        return room
    }

    @Test("T9.4: a saved game comes back as it was, whatever happened since")
    func saveAndLoad() async throws {
        let room = try await playedRoom()
        let guardian = try #require(room.entity(ofClass: "monster_berserk"))
        let victim = try room.addVictim(health: 77)
        try await room.server.run(.save, CommandLine("save one"))
        #expect(room.console.contains("Done."))
        let time = room.world.level.time
        let calls = room.world.random.callCount
        try await room.run(frames: 10)
        try room.change { world, engine in
            world.free(guardian, in: &engine)
            world[victim].health = 5
        }
        try await room.server.run(.load, CommandLine("load one"))
        #expect(room.world.level.time == time)
        #expect(room.world.random.callCount == calls)
        #expect(room.world[victim].health == 77)
        #expect(room.world[guardian].className == "monster_berserk")
        #expect(room.world[guardian].monster.kind == .berserk)
        try await room.run(frames: 5)
    }

    @Test("T9.4: a saved game can be loaded by a program that has only just begun")
    func loadAtFirst() async throws {
        let room = try await playedRoom()
        try await room.server.run(.save, CommandLine("save one"))
        let time = room.world.level.time
        try await room.server.run(.killServer, CommandLine("killserver"))
        #expect(room.server.game == nil)
        try await room.server.run(.load, CommandLine("load one"))
        #expect(room.world.level.time == time)
        #expect(room.server.levelName == "room")
    }

    @Test("T9.6: a level is as the players left it when they come back, and a new unit forgets it")
    func returnToLevel() async throws {
        let room = try await playedRoom()
        let victim = try room.addVictim(health: 77)
        try await room.server.run(.gameMap, CommandLine("gamemap room"))
        #expect(room.world[victim].health == 77)
        try await room.server.run(.gameMap, CommandLine("gamemap *room"))
        #expect(room.world[victim].className != "victim")
    }

    @Test(
        "B-9.18: a name that leads elsewhere is refused, and nothing is written",
        arguments: ["../outside", "a/b", "a\\b", "..", "CURRENT", "x..y"])
    func badNames(name: String) async throws {
        let room = try await playedRoom()
        let before = try files(of: room)
        try await room.server.run(.save, CommandLine("save \"\(name)\""))
        let time = room.world.level.time
        try await room.server.run(.load, CommandLine("load \"\(name)\""))
        let console = room.console
        #expect(console.contains("Bad savedir.") || console.contains("Can't save to 'current'"))
        #expect(room.world.level.time == time || name == "CURRENT")
        #expect(try files(of: room) == before)
    }

    @Test("B-9.25: a deathmatch leaves the saved games alone")
    func deathmatch() async throws {
        let room = try await playedRoom()
        let place = "own/baseq2/save/save0/server.q2save"
        let autosave = try Data(contentsOf: room.folder.location(place))
        room.server.variables.set("deathmatch", to: "1")
        try await room.server.run(.map, CommandLine("map room"))
        #expect(room.server.variables["deathmatch"]?.value == 1)
        try await room.server.run(.gameMap, CommandLine("gamemap room"))
        #expect(try Data(contentsOf: room.folder.location(place)) == autosave)
        #expect(try !files(of: room).contains { $0.contains("current/") })
    }

    /// Returns the paths of all files that the server has written.
    ///
    /// - Parameter room: The room.
    /// - Returns: The paths, sorted.
    /// - Throws: An error if the folder can't be read.
    private func files(of room: GameRoom) throws -> [String] {
        try FileManager.default.subpathsOfDirectory(atPath: room.folder.url.path()).filter { $0.hasPrefix("own/") }
            .sorted()
    }

    // MARK: Files that can't be used

    /// What is done to a file of a saved game.
    enum Damage: String, CaseIterable {
        /// One bit is another.
        case flippedBit

        /// The last part is missing.
        case truncated

        /// Nothing is left.
        case empty

        /// Another game wrote it.
        case otherGame

        /// A later program wrote it.
        case laterVersion

        /// id's program wrote it.
        case retail

        /// The end of the message about it.
        var message: String {
            switch self {
            case .flippedBit, .truncated, .empty: "it is damaged"
            case .otherGame: "it belongs to the game rogue"
            case .laterVersion: "it has version 2, and this program reads version 1"
            case .retail: "it is not a saved game of this program"
            }
        }

        /// Returns the bytes of the damaged file.
        ///
        /// - Parameter bytes: The bytes of the good one.
        /// - Returns: The bytes.
        func applied(to bytes: [UInt8]) -> [UInt8] {
            var bytes = bytes
            switch self {
            case .flippedBit: bytes[bytes.count / 2] ^= 1
            case .truncated: bytes.removeLast(100)
            case .empty: bytes = []
            case .otherGame:
                bytes = (try? SaveFile.bytes(of: "nothing", game: "rogue")) ?? []
            case .laterVersion: bytes[8] = 2
            case .retail: bytes = Array("Feb 15 1999".utf8) + [UInt8](repeating: 0, count: 5000)
            }
            return bytes
        }
    }

    @Test(
        "T9.5, B-9.20: a file that can't be used gives a message and changes nothing", arguments: Damage.allCases,
        ["server.q2save", "room.q2level"])
    func badFiles(damage: Damage, file: String) async throws {
        let room = try await playedRoom()
        try await room.server.run(.save, CommandLine("save one"))
        let url = room.folder.location("own/baseq2/save/one/\(file)")
        try Data(damage.applied(to: Array(try Data(contentsOf: url)))).write(to: url)
        try await room.run(frames: 3)
        let current = try Data(contentsOf: room.folder.location("own/baseq2/save/current/server.q2save"))
        let time = room.world.level.time
        _ = room.console
        try await room.server.run(.load, CommandLine("load one"))
        #expect(room.console.contains(damage == .empty ? "Couldn't load one" : damage.message))
        #expect(room.world.level.time == time)
        #expect(try Data(contentsOf: room.folder.location("own/baseq2/save/current/server.q2save")) == current)
        try await room.run(frames: 3)
    }

    @Test("T9.5: there is no such saved game")
    func missingSave() async throws {
        let room = try await playedRoom()
        try await room.server.run(.load, CommandLine("load none"))
        #expect(room.console.contains("No such savegame: none"))
        #expect(room.server.engine.phase == .playing)
    }

    @Test("T9.5: every cut of a file is refused")
    func everyCut() throws {
        let bytes = try SaveFile.bytes(of: ["a": 1], game: "baseq2")
        for count in 0..<bytes.count {
            #expect(throws: SaveFileError.self) {
                try SaveFile.value([String: Int].self, in: Array(bytes.prefix(count)), game: "baseq2")
            }
        }
        #expect(try SaveFile.value([String: Int].self, in: bytes, game: "baseq2") == ["a": 1])
    }

    @Test("T9.5: a small file that would unpack to a huge one is refused")
    func bomb() throws {
        let huge = Data(repeating: 0x20, count: SaveFile.sizeLimit + 1)
        let packed = try SaveFile.packed(huge)
        #expect(packed.count < 1 << 20)
        var content: [UInt8] = [6] + Array("baseq2".utf8) + packed
        content = Array("SQ2SAVE\n".utf8) + [1, 0, 0, 0] + SHA256.hash(data: content) + content
        #expect(throws: SaveFileError.damaged) {
            try SaveFile.value([Int].self, in: content, game: "baseq2")
        }
    }

    // MARK: Files that someone made

    /// What a hostile file holds, though its header is good.
    enum Trick: CaseIterable {
        /// It sets a variable that no saved game has.
        case setting

        /// Its map runs a command.
        case mapCommand

        /// Its map is in another folder.
        case mapElsewhere

        /// It has more players than the game.
        case players

        /// A player chose an item that isn't there.
        case item
    }

    @Test("B-9.19: a file with a good header and hostile values is refused", arguments: Trick.allCases)
    func hostileFiles(trick: Trick) async throws {
        let room = try await playedRoom()
        try await room.server.run(.save, CommandLine("save one"))
        let url = room.folder.location("own/baseq2/save/one/server.q2save")
        var saved = try SaveFile.value(
            SavedServer<BaseGame>.self, in: Array(try Data(contentsOf: url)), game: room.server.files.game.folderName)
        switch trick {
        case .setting: saved.settings["rcon_password"] = "open"
        case .mapCommand: saved.mapCommand = "room\nquit"
        case .mapElsewhere: saved.mapCommand = "../../secret"
        case .players: saved.session.players.append(saved.session.players[0])
        case .item: saved.session.players[0].belongings.selectedItem = ItemIndex(rawValue: 200)
        }
        try Data(try SaveFile.bytes(of: saved, game: room.server.files.game.folderName)).write(to: url)
        let time = room.world.level.time
        try await room.server.run(.load, CommandLine("load one"))
        #expect(room.console.contains("Couldn't load one"))
        #expect(room.world.level.time == time)
        #expect(room.server.variables["rcon_password"]?.text != "open")
    }

    @Test(
        "B-9.21: numbers come back with every bit",
        arguments: [0, -0.0, .leastNonzeroMagnitude, 0.1, .infinity, -.infinity, .nan] as [Float])
    func everyBit(number: Float) throws {
        let bytes = try SaveFile.bytes(of: [number, 0], game: "")
        let read = try SaveFile.value([Float].self, in: bytes, game: "")
        #expect(read[0].bitPattern == number.bitPattern)
    }
}
