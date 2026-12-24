// SPDX-License-Identifier: GPL-2.0-or-later
// server_t of id's server/server.h, and the functions of sv_game.c that look at the level only.
public import Quake2Assets
public import Quake2Collision
public import Quake2Commands
public import Quake2Foundation
public import Quake2Game
public import Quake2Networking

/// How far a level is (`server_state_t`).
///
/// ```swift
/// guard engine.phase == .playing else { return }
/// ```
public enum ServerPhase: Int, Sendable {
    /// No level is loaded.
    case dead

    /// The level is being filled.
    case loading

    /// The level is played.
    case playing

    /// A film is shown instead of a level.
    case cinematic

    /// A recorded game is shown.
    case demo

    /// A picture is shown.
    case picture
}

/// The running level with its players: what a game reaches through ``GameEngine``.
///
/// ``GameServer`` keeps the engine beside the game and passes it to each of the game's functions. A request that can't
/// be carried out sets ``failure``, and the server ends the level when the game returns.
///
/// ```swift
/// try game.runFrame(in: &engine)
/// if let failure = engine.takeFailure() { throw failure }
/// ```
public struct ServerEngine: GameEngine, Sendable {
    /// The most letters of a text that the game prints (bug B-6.2).
    static let printLimit = 1023

    /// The map with everything in it.
    var world: ServerWorld

    /// Which areas of the map have an open way between them.
    var areas: AreaConnections

    /// How far the level is.
    public internal(set) var phase = ServerPhase.dead {
        didSet {
            world.isLoading = phase == .loading
            variables.isServerRunning = phase != .dead
        }
    }

    /// The texts that every client has.
    public internal(set) var configStrings = ConfigStrings()

    /// The places for players.
    var clients: [ServerClient] = []

    /// What the game and the server share of each player.
    private var players: [SharedPlayer?] = []

    /// How many places for entities the server looks at.
    public var entityCount = 1 {
        didSet { entityCount = min(max(entityCount, 1), MessageLimits.entityCount) }
    }

    /// The console's variables.
    public var variables = ConsoleVariables()

    /// The words of the command that the game is asked to carry out.
    public internal(set) var commandLine = CommandLine("")

    /// The commands that wait for the console.
    var commandText = ""

    /// The list of addresses that the game wants to be written, if any.
    var addressList: String?

    /// The texts that wait for the console.
    var output = ""

    /// The messages for everyone since the last recorded frame, or `nil` while nothing is recorded.
    var recordedMessages: [UInt8]?

    /// Why the level can't go on, or `nil`.
    private var requestFailure: EngineError?

    /// Creates an engine without a level.
    init() {
        world = ServerWorld(map: .empty)
        areas = AreaConnections(.empty)
    }

    /// Makes the places for players.
    ///
    /// - Parameter count: How many there are.
    mutating func makePlaces(_ count: Int) {
        clients = (0..<count).compactMap { EntityNumber($0 + 1) }.map { ServerClient(entity: $0) }
        players = Array(repeating: nil, count: clients.count)
    }

    /// Returns why the level can't go on, and forgets it.
    ///
    /// - Returns: The first failure since the last call, or `nil`.
    mutating func takeFailure() -> EngineError? {
        defer {
            requestFailure = nil
            world.failure = nil
        }
        return requestFailure ?? world.failure
    }

    /// Notes that the level can't go on.
    ///
    /// - Parameter message: What the console says.
    mutating func fail(_ message: String) {
        if requestFailure == nil { requestFailure = .drop(message) }
    }

    /// Returns a player's place.
    ///
    /// - Parameter number: The player's entity.
    /// - Returns: The place among ``clients``, or `nil` if the entity isn't a player.
    func place(of number: EntityNumber) -> Int? {
        clients.indices.contains(number.index - 1) ? number.index - 1 : nil
    }

    // MARK: Entities

    /// Accesses the shared part of an entity.
    ///
    /// - Parameter number: The entity.
    public subscript(number: EntityNumber) -> SharedEntity {
        _read { yield world[number] }
        _modify { yield &world[number] }
    }

    /// Accesses what the server sends to a player about the player, or `nil` before the game has set it up.
    ///
    /// - Parameter number: The player's entity. Any other entity has none.
    public subscript(player number: EntityNumber) -> SharedPlayer? {
        get { place(of: number).flatMap { players[$0] } }
        set { if let place = place(of: number) { players[place] = newValue } }
    }

    /// Returns a reference that lasts until the game frees the entity.
    ///
    /// - Parameter number: The entity.
    /// - Returns: The reference.
    public func reference(to number: EntityNumber) -> EntityReference { world.reference(to: number) }

    /// Returns the entity that a reference was made for, or `nil` if the game has freed it since.
    ///
    /// - Parameter reference: The reference, or `nil`.
    /// - Returns: The entity.
    public func entity(_ reference: EntityReference?) -> EntityNumber? { world.entity(reference) }

    /// Puts an entity where its state says it is (`linkentity`).
    ///
    /// - Parameter number: The entity.
    public mutating func link(_ number: EntityNumber) { world.link(number) }

    /// Takes an entity out of the world (`unlinkentity`).
    ///
    /// - Parameter number: The entity.
    public mutating func unlink(_ number: EntityNumber) { world.unlink(number) }

    /// Returns whether an entity is in the world, where others can touch or notice it.
    ///
    /// - Parameter number: The entity.
    /// - Returns: `true` if it is.
    public func isLinked(_ number: EntityNumber) -> Bool { world.isLinked(number) }

    /// The entities that others can touch or notice, in the order in which a search finds them.
    ///
    /// - Complexity: O(*n*), where *n* is the number of such entities.
    public var linkOrder: [EntityNumber] { world.linkOrder }

    /// Puts entities of a saved game into the world as they were, in place of all that are there.
    ///
    /// - Parameter order: The entities, as ``linkOrder`` gave them.
    public mutating func restoreLinks(_ order: [EntityNumber]) { world.restoreLinks(order) }

    /// Gives an entity a model; one of the map's own, such as `*3`, also gives it its box and links it (`setmodel`).
    ///
    /// - Parameters:
    ///   - name: The model's name.
    ///   - number: The entity.
    public mutating func setModel(_ name: String, of number: EntityNumber) {
        let index = modelIndex(named: name)
        world[number].state.model = index
        guard name.hasPrefix("*") else { return }
        guard let model = Int(name.dropFirst()), world.map.models.indices.dropFirst().contains(model) else {
            fail("CM_InlineModel: bad number")
            return
        }
        world.setBrushModel(index, to: model)
        world[number].box = world.map.models[model].bounds
        world.link(number)
    }

    // MARK: The world

    /// Returns the linked entities whose boxes touch a box (`BoxEdicts`).
    ///
    /// - Parameters:
    ///   - box: The box in the map.
    ///   - kind: Whether those that stop things are wanted, or the triggers.
    ///   - limit: The most entities to return.
    /// - Returns: The entities in the order in which the server finds them.
    public mutating func entities(in box: BoundingBox, of kind: AreaKind, limit: Int) -> [EntityNumber] {
        world.entities(in: box, of: kind, limit: limit)
    }

    /// Sweeps a box through the map and everything solid in it (`trace`).
    ///
    /// - Parameters:
    ///   - query: The move.
    ///   - passed: An entity that isn't hit, nor is what it owns or what owns it; or `nil`.
    /// - Returns: How far the box got, and what it hit: the map if nothing was hit.
    public mutating func trace(
        _ query: TraceQuery, passing passed: EntityNumber?
    ) -> MovementContact<EntityNumber> {
        world.trace(query, passing: passed)
    }

    /// Returns the name of a surface's texture (`csurface_t`).
    ///
    /// - Parameter surface: The surface, from a trace.
    /// - Returns: The name, or an empty string for a surface without a texture.
    public func textureName(of surface: TraceSurface) -> String { world.map.textureName(of: surface) }

    /// Returns what there is at a point (`pointcontents`).
    ///
    /// - Parameter point: The point.
    /// - Returns: The contents of the map and of every solid entity there.
    public mutating func contents(at point: SIMD3<Float>) -> Contents { world.contents(at: point) }

    /// Moves a player as the player's own machine will expect it (`Pmove`).
    ///
    /// - Parameter move: Who moves, from where and by which command.
    /// - Returns: Where the player is now, and what was touched.
    public mutating func run(_ move: PlayerMove) -> MovementResult<EntityNumber> {
        // The text is what the clients predict with, so both sides always agree (sv_init.c: SV_SpawnServer).
        world.run(move, hasAirAcceleration: Double(cText: configStrings[.airAcceleration]) != 0)
    }

    /// Returns whether something at one point can be seen or heard at another (`inPVS` and `inPHS`).
    ///
    /// A closed door between two areas stops both. Inside solid rock nothing is seen or heard (bug B-6.20).
    ///
    /// - Parameters:
    ///   - point: The one point.
    ///   - other: The other point.
    ///   - sense: Sight or hearing.
    /// - Returns: `true` if it may be noticed. Walls inside a cluster aren't looked at.
    public func isNoticeable(_ point: SIMD3<Float>, from other: SIMD3<Float>, by sense: BSPVisibility.Sense) -> Bool {
        let map = world.map
        let first = map.leafs[map.leaf(at: point)]
        let second = map.leafs[map.leaf(at: other)]
        guard let cluster = second.cluster else { return false }
        let clusters = map.clusters(from: first.cluster, by: sense)
        return clusters.contains(cluster) && areas.areConnected(first.area, second.area)
    }

    /// Opens or closes the way between two areas (`SetAreaPortalState`).
    ///
    /// - Parameters:
    ///   - number: The number of the door in the map.
    ///   - isOpen: `true` to open it.
    public mutating func setAreaPortal(_ number: Int, isOpen: Bool) {
        // id's code read past the map's list here (bug B-4.1).
        if !areas.setPortal(number, isOpen: isOpen) { output += "areaportal \(number) doesn't exist\n" }
    }

    /// Returns whether there is an open way between two areas (`AreasConnected`).
    ///
    /// - Parameters:
    ///   - first: The one area.
    ///   - second: The other area.
    /// - Returns: `true` if there is.
    public func areConnected(_ first: Int, _ second: Int) -> Bool { areas.areConnected(first, second) }

    // MARK: The console

    /// Leaves a command for the server's console to carry out later (`AddCommandString`).
    ///
    /// - Parameter text: The command, with its new line.
    public mutating func addCommand(_ text: String) { commandText += text }

    /// Leaves the list of addresses for the host to write.
    ///
    /// - Parameter text: The commands that make the list.
    public mutating func saveAddressList(_ text: String) { addressList = text }
}
