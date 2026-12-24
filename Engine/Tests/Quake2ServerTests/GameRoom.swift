// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// The base game in a room of 64 units, whose map has the entities that a test wants.
///
/// It needs no retail data.
///
/// The map has one brush model, `*1`, which fills the room.
///
/// ```swift
/// let room = try await GameRoom(entities: [["classname": "func_timer", "targetname": "clock"]])
/// let timer = try #require(room.entity(ofClass: "func_timer"))
/// ```
@ServerActor
final class GameRoom {
    /// The server.
    let server: GameServer<BaseGame>

    /// The folder with the map, in `data`, and with what the server writes, in `own`.
    let folder: TemporaryFolder

    /// The host's clock.
    private var clock: Int32 = 0

    /// Starts the map.
    ///
    /// - Parameters:
    ///   - entities: The entities behind the world, each with its keys.
    ///   - world: More keys of the world.
    ///   - settings: Console variables that are set before.
    ///   - rules: What is added to the rules.
    ///   - hasFloor: Whether the rock under the room stops what moves and hides what is in it.
    /// - Throws: An error if the level doesn't start.
    init(
        entities: [[String: String]] = [], world: [String: String] = [:], settings: [String: String] = [:],
        rules: any GameRules = BaseRules(), hasFloor: Bool = false
    ) async throws {
        folder = try TemporaryFolder()
        var builder = BSPBuilder()
        builder.lumps[13] += builder.lumps[13]
        if hasFloor { builder.put(Int16(1), in: 8, at: 26) }  // the number of brushes in the rock
        let all = [["classname": "worldspawn"].merging(world) { $1 }] + entities
        let text = all.map { keys in
            "{\n" + keys.sorted { $0.key < $1.key }.map { "\"\($0.key)\" \"\($0.value)\"\n" }.joined() + "}\n"
        }
        builder.lumps[0] = Array(text.joined().utf8) + [0]
        var archive = PAKBuilder()
        archive.add("maps/room.bsp", String(latin1: builder.bytes))
        try folder.write(archive.bytes, to: "data/baseq2/pak0.pak")
        try folder.write("", to: "own/readme.txt")
        let folders = try GameFolders(data: folder.location("data"), writeRoot: folder.location("own"))
        let files = try GameFileSystem(folders)
        server = GameServer(files: files, transport: ScriptedTransport()) { BaseGame(rules: rules) }
        for (name, value) in settings { server.variables.set(name, to: value) }
        try await server.run(.map, CommandLine("map room"))
    }

    /// The game's state.
    var world: GameWorld { server.game?.world ?? GameWorld() }

    /// What the console has shown since it was last asked.
    var console: String { server.takeOutput() }

    /// Returns the first entity of a class.
    ///
    /// - Parameter name: The class name.
    /// - Returns: The entity, or `nil`.
    func entity(ofClass name: String) -> EntityNumber? { world.entity(ofClass: name, after: nil, in: server.engine) }

    /// Changes the game's state from outside.
    ///
    /// - Parameter change: The change.
    /// - Returns: What the change returns.
    /// - Throws: What the change throws.
    @discardableResult
    func change<Result>(_ change: (inout GameWorld, inout ServerEngine) throws -> Result) throws -> Result {
        guard var game = server.game.take() else { throw EngineError.drop("no game") }
        defer { server.game = game }
        return try change(&game.world, &server.engine)
    }

    /// Lets the game play some frames.
    ///
    /// Right after a map is loaded the server's clock is ahead, and the first tenth of a second plays none. So this
    /// counts the game's frames and not the time.
    ///
    /// - Parameter frames: How many frames.
    /// - Throws: An error if the level ends, or if the game stands still.
    func run(frames: Int = 1) async throws {
        let end = world.level.frameNumber + Int32(frames)
        for _ in 0..<(frames + 2) where world.level.frameNumber < end {
            clock += 100
            try await server.advance(by: 100, at: clock)
        }
        try #require(world.level.frameNumber == end, "the game stands still")
    }

    /// Puts a slab into the room that stops what moves and that nothing can move.
    ///
    /// - Parameter origin: Its middle. It is 60 units wide and 2 high.
    /// - Throws: An error if the level is full.
    func addSlab(at origin: SIMD3<Float>) throws {
        try change { world, engine in
            let slab = try world.spawn(in: &engine)
            engine[slab].solidity = .box
            engine[slab].box = BoundingBox(from: [-30, -30, -1], to: [30, 30, 1])
            engine[slab].state.origin = origin
            engine.link(slab)
        }
    }

    /// Puts something that can be hurt into the room.
    ///
    /// - Parameters:
    ///   - health: Its health.
    ///   - origin: Where it is.
    /// - Returns: The entity.
    /// - Throws: An error if the level is full.
    func addVictim(health: Int32 = 100, at origin: SIMD3<Float> = [32, 32, 32]) throws -> EntityNumber {
        try change { world, engine in
            let victim = try world.spawn(in: &engine)
            world[victim].className = "victim"
            world[victim].health = health
            world[victim].vulnerability = .hurt
            engine[victim].solidity = .box
            engine[victim].box = BoundingBox(from: SIMD3(-8, -8, -8), to: SIMD3(8, 8, 8))
            engine[victim].state.origin = origin
            engine.link(victim)
            return victim
        }
    }
}
