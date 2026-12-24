// SPDX-License-Identifier: GPL-2.0-or-later
// The Swift twin of the reference's headless/scripted_game.c.
import Quake2Collision
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// A small game that uses everything of ``GameEngine``, to compare the server with id's.
///
/// It has some of the map's own models as movers, a crowd of things of every kind that the server tells apart, and
/// players who move through `PlayerMovement`. The console variables `spot_x`, `spot_y`, `spot_z`, `movers`, `portals`
/// and `areas` say where the crowd is and what the map has.
///
/// ```swift
/// let server = GameServer(files: files, transport: transport) { ScriptedGame() }
/// ```
struct ScriptedGame: UnsavedGame {
    /// How many things the crowd has.
    static let crowdCount = 48

    /// How many rockets can fly at once.
    static let rocketCount = 8

    /// What the game keeps of a player.
    struct Player: Sendable {
        /// The name.
        var name = ""

        /// How many things the player ran into.
        var score: Int32 = 0

        /// How many triggers the player stood in.
        var items: Int32 = 0

        /// The buttons of the last command.
        var held: UInt8 = 0

        /// Where the last command left the player.
        var last = MovementState()
    }

    /// The game's random numbers.
    var random = GameRandom()

    /// The players.
    var players: [Player] = []

    /// The frames that each rocket has left.
    var life = [Int](repeating: 0, count: rocketCount)

    /// Where each rocket flies.
    var heading = [SIMD3<Float>](repeating: .zero, count: rocketCount)

    /// The middle of the crowd.
    var spot = SIMD3<Float>.zero

    /// How many movers there are.
    var movers = 0

    /// How many doors between areas the map has.
    var portals = 1

    /// How many areas the map has.
    var areas = 1

    /// The number of the frame.
    var frame: Int32 = 0

    /// The three models of the crowd.
    var models: [ModelIndex] = []

    /// The four sounds, of which the last is none.
    var sounds: [SoundIndex] = []

    /// What the questions about sight, hearing and areas gave.
    var noticed: Int32 = 0

    // MARK: Numbers

    /// Returns a random number.
    ///
    /// - Parameter count: The number of choices.
    /// - Returns: 0 up to but not including the count.
    mutating func below(_ count: Int) -> Int {
        Int(random.next()) % count
    }

    /// Returns a random distance.
    ///
    /// - Parameter reach: The largest.
    /// - Returns: A number between minus the largest and the largest.
    mutating func spread(_ reach: Float) -> Float {
        let part = Float(random.next() % 2001 - 1000) / 1000
        return part * reach
    }

    /// Returns a random vector.
    ///
    /// - Parameter reach: The largest number on each axis.
    /// - Returns: The vector.
    mutating func spreadVector(_ reach: Float) -> SIMD3<Float> {
        let x = spread(reach)
        let y = spread(reach)
        let z = spread(reach)
        return SIMD3(x, y, z)
    }

    /// Returns a random point near the crowd.
    ///
    /// - Parameter reach: The furthest on each axis.
    /// - Returns: The point.
    mutating func somewhere(_ reach: Float) -> SIMD3<Float> {
        spreadVector(reach) + spot
    }

    /// Returns the entity in a place.
    ///
    /// - Parameter index: The place, which exists.
    /// - Returns: The entity.
    static func entity(_ index: Int) -> EntityNumber {
        EntityNumber(index) ?? .world
    }

    /// Returns the entity of one of the crowd, or of a rocket behind it.
    ///
    /// - Parameter index: Which one.
    /// - Returns: The entity.
    func crowd(_ index: Int) -> EntityNumber {
        Self.entity(1 + players.count + movers + index)
    }

    // MARK: GameModule

    mutating func start(in engine: inout some GameEngine) throws(EngineError) {
        engine.variables.register("maxclients", default: "4", flags: [.serverInfo, .latch])
        let limit = Int(engine.variables["maxclients"]?.value ?? 1)
        engine.variables.register("gamename", default: "scripted", flags: [.serverInfo, .latch])
        players = Array(repeating: Player(), count: limit)
        engine.entityCount = limit + 1
    }

    mutating func shutDown(in engine: inout some GameEngine) {}

    mutating func runFrame(in engine: inout some GameEngine) throws(EngineError) {
        frame += 1
        for index in 0..<movers {
            let mover = Self.entity(1 + players.count + index)
            engine[mover].state.origin.z = Float(8 * ((Int(frame) + index) & 15))
            engine.link(mover)
        }
        for index in 0..<Self.crowdCount { change(index, in: &engine) }
        for index in 0..<Self.rocketCount { runRocket(index, in: &engine) }
        sendMessage(in: &engine)
        sendMessage(in: &engine)
        if frame % 64 == 0 { _ = engine.soundIndex(named: "late/\(frame).wav") }
        if frame % 8 == 0 {
            let number = below(portals)
            engine.setAreaPortal(number, isOpen: below(2) != 0)
        }
        lookAround(in: &engine)
        for player in players.indices { update(player, in: &engine) }
    }

    mutating func connect(
        _ player: EntityNumber, userInfo: inout InfoString, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        if userInfo["skin"] == "male/banned" {
            try? userInfo.set("You are banned.", forKey: "rejmsg")
            return false
        }
        if userInfo["skin"] == "male/unwanted" { return false }
        engine[player: player] = SharedPlayer()
        let name = players[player.index - 1].name
        players[player.index - 1] = Player()
        players[player.index - 1].name = name
        engine.print("\(userInfo["name"] ?? "") connected\n", to: nil, level: .high)
        return true
    }

    mutating func update(
        _ userInfo: inout InfoString, of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let index = player.index - 1
        players[index].name = userInfo["name"] ?? ""
        if let slot = ConfigStringIndex.playerSkin(index) {
            engine.setConfigString(slot, to: "\(players[index].name)\\\(userInfo["skin"] ?? "")")
        }
        let fieldOfView = Int32(cText: userInfo["fov"] ?? "")
        engine[player: player]?.state.fieldOfView = fieldOfView < 1 ? 90 : Float(min(fieldOfView, 160))
    }

    mutating func begin(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let index = player.index - 1
        engine[player].isInUse = true
        engine[player].solidity = .box
        engine[player].clipMask = .playerSolidMask
        engine[player].state.model = .playerWeapon
        engine[player].state.skin = UInt32(index)
        engine[player].box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
        engine[player: player]?.state.movement = MovementState()
        engine[player: player]?.state.movement.gravity = 800
        players[index].last = MovementState()
        putAtStart(player, in: &engine)
        engine.link(player)
        let flash = PlayerFlashMessage(entity: player, weapon: .login)
        engine.send(.playerFlash(flash), to: .withinSight(of: engine[player].state.origin), isReliable: false)
        engine.broadcast("\(players[index].name) entered the game\n", level: .high)
    }

    mutating func disconnect(_ player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        engine.broadcast("\(players[player.index - 1].name) left the game\n", level: .high)
        engine.unlink(player)
        engine[player].state.model = .none
        engine[player].solidity = .none
        engine[player].isInUse = false
        if let slot = ConfigStringIndex.playerSkin(player.index - 1) { engine.setConfigString(slot, to: "") }
    }

    mutating func runCommand(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let line = engine.commandLine
        switch line.name {
        case "say": engine.broadcast("\(players[player.index - 1].name): \(line.argumentText)\n", level: .chat)
        case "wave": putAtStart(player, in: &engine)
        default:
            let words = "\(line.arguments.count) words, \(line[0]) and \(line[1]): \(line.argumentText)\n"
            engine.print(words, to: player, level: .high)
        }
    }

    mutating func runServerCommand(in engine: inout some GameEngine) throws(EngineError) {
        engine.broadcast("server says \(engine.commandLine.argumentText)\n", level: .high)
    }

    /// Puts a player where the players of the map begin.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: The engine.
    private func putAtStart(_ player: EntityNumber, in engine: inout some GameEngine) {
        let index = player.index - 1
        let origin = spot + SIMD3(Float(index % 4 * 40), Float(index / 4 % 4 * 40), 0)
        engine[player].state.origin = origin
        engine[player: player]?.state.movement.origin = SIMD3<Int16>(origin * 8, rounding: .towardZero)
        engine[player].state.event = .playerTeleport
    }
}
