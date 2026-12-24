// SPDX-License-Identifier: GPL-2.0-or-later
// game_import_t of id's game/game.h.
public import Quake2Assets
public import Quake2Collision
public import Quake2Commands
public import Quake2Foundation
public import Quake2Networking

/// A type that gives a game what it needs of the server.
///
/// The server passes its engine to each function of a ``GameModule``. The engine holds the shared part of every
/// entity, so the game changes an entity through it and then links it.
///
/// A request that can't be carried out, such as a 256th model, ends the level once the game's function returns. The
/// functions that make such requests therefore don't throw.
///
/// ```swift
/// engine[door].state.origin.z += 8
/// engine.link(door)
/// engine.play(SoundRequest(engine.soundIndex(named: "doors/dr1_mid.wav"), of: door))
/// ```
public protocol GameEngine {
    // MARK: Entities

    /// Accesses the shared part of an entity.
    ///
    /// - Parameter number: The entity.
    subscript(number: EntityNumber) -> SharedEntity { get set }

    /// Accesses what the server sends to a player about the player, or `nil` before the game has set it up.
    ///
    /// - Parameter number: The player's entity. Any other entity has none.
    subscript(player number: EntityNumber) -> SharedPlayer? { get set }

    /// How many places for entities the server looks at, the map's and the players' included (`num_edicts`).
    var entityCount: Int { get set }

    /// Returns a reference that lasts until the game frees the entity.
    ///
    /// - Parameter number: The entity.
    /// - Returns: The reference.
    func reference(to number: EntityNumber) -> EntityReference

    /// Returns the entity that a reference was made for, or `nil` if the game has freed it since.
    ///
    /// - Parameter reference: The reference, or `nil`.
    /// - Returns: The entity.
    func entity(_ reference: EntityReference?) -> EntityNumber?

    /// Puts an entity where its state says it is (`linkentity`).
    ///
    /// - Parameter number: The entity.
    mutating func link(_ number: EntityNumber)

    /// Takes an entity out of the world (`unlinkentity`).
    ///
    /// - Parameter number: The entity.
    mutating func unlink(_ number: EntityNumber)

    /// Returns whether an entity is in the world, where others can touch or notice it.
    ///
    /// An entity that nothing can touch never is, even after it was linked.
    ///
    /// - Parameter number: The entity.
    /// - Returns: `true` if it is.
    func isLinked(_ number: EntityNumber) -> Bool

    /// The entities that others can touch or notice, in the order in which ``entities(in:of:limit:)`` finds them.
    ///
    /// - Complexity: O(*n*), where *n* is the number of such entities.
    var linkOrder: [EntityNumber] { get }

    /// Puts entities of a saved game into the world as they were, in place of all that are there.
    ///
    /// Unlike ``link(_:)`` it works nothing out anew.
    ///
    /// - Parameter order: The entities, as ``linkOrder`` gave them.
    mutating func restoreLinks(_ order: [EntityNumber])

    /// Gives an entity a model; one of the map's own, such as `*3`, also gives it its box and links it (`setmodel`).
    ///
    /// - Parameters:
    ///   - name: The model's name.
    ///   - number: The entity.
    mutating func setModel(_ name: String, of number: EntityNumber)

    // MARK: The world

    /// Returns the linked entities whose boxes touch a box (`BoxEdicts`).
    ///
    /// - Parameters:
    ///   - box: The box in the map.
    ///   - kind: Whether those that stop things are wanted, or the triggers.
    ///   - limit: The most entities to return.
    /// - Returns: The entities in the order in which the server finds them.
    mutating func entities(in box: BoundingBox, of kind: AreaKind, limit: Int) -> [EntityNumber]

    /// Sweeps a box through the map and everything solid in it (`trace`).
    ///
    /// - Parameters:
    ///   - query: The move.
    ///   - passed: An entity that isn't hit, nor is what it owns or what owns it; or `nil`.
    /// - Returns: How far the box got, and what it hit: the map if nothing was hit.
    mutating func trace(_ query: TraceQuery, passing passed: EntityNumber?) -> MovementContact<EntityNumber>

    /// Returns the name of a surface's texture (`csurface_t`).
    ///
    /// - Parameter surface: The surface, from a trace.
    /// - Returns: The name, or an empty string for a surface without a texture.
    func textureName(of surface: TraceSurface) -> String

    /// Returns what there is at a point (`pointcontents`).
    ///
    /// - Parameter point: The point.
    /// - Returns: The contents of the map and of every solid entity there.
    mutating func contents(at point: SIMD3<Float>) -> Contents

    /// Moves a player as the player's own machine will expect it (`Pmove`).
    ///
    /// - Parameter move: Who moves, from where and by which command.
    /// - Returns: Where the player is now, and what was touched.
    mutating func run(_ move: PlayerMove) -> MovementResult<EntityNumber>

    /// Returns whether something at one point can be seen or heard at another (`inPVS` and `inPHS`).
    ///
    /// A closed door between two areas stops both. Inside solid rock nothing is seen or heard (bug B-6.20).
    ///
    /// - Parameters:
    ///   - point: The one point.
    ///   - other: The other point.
    ///   - sense: Sight or hearing.
    /// - Returns: `true` if it may be noticed. Walls inside a cluster aren't looked at.
    func isNoticeable(_ point: SIMD3<Float>, from other: SIMD3<Float>, by sense: BSPVisibility.Sense) -> Bool

    /// Opens or closes the way between two areas (`SetAreaPortalState`).
    ///
    /// - Parameters:
    ///   - number: The number of the door in the map.
    ///   - isOpen: `true` to open it.
    mutating func setAreaPortal(_ number: Int, isOpen: Bool)

    /// Returns whether there is an open way between two areas (`AreasConnected`).
    ///
    /// - Parameters:
    ///   - first: The one area.
    ///   - second: The other area.
    /// - Returns: `true` if there is.
    func areConnected(_ first: Int, _ second: Int) -> Bool

    // MARK: What clients load

    /// Changes one of the texts that every client has (`configstring`).
    ///
    /// - Parameters:
    ///   - index: Which text.
    ///   - text: The new text.
    mutating func setConfigString(_ index: ConfigStringIndex, to text: String)

    /// Returns the place of a model in the server's list, and adds it if it is new (`modelindex`).
    ///
    /// - Parameter name: The model's file, or an empty string for none.
    /// - Returns: The place.
    mutating func modelIndex(named name: String) -> ModelIndex

    /// Returns the place of a sound in the server's list, and adds it if it is new (`soundindex`).
    ///
    /// - Parameter name: The sound's file in the folder `sound`, or an empty string for none.
    /// - Returns: The place.
    mutating func soundIndex(named name: String) -> SoundIndex

    /// Returns the place of an image in the server's list, and adds it if it is new (`imageindex`).
    ///
    /// - Parameter name: The image's name, or an empty string for none.
    /// - Returns: The place, or 0 for none.
    mutating func imageIndex(named name: String) -> UInt8

    // MARK: Messages

    /// Starts a sound for all who can hear it (`sound` and `positioned_sound`).
    ///
    /// - Parameter request: The sound, and where it comes from.
    mutating func play(_ request: SoundRequest)

    /// Sends a message to the players it concerns (`multicast`).
    ///
    /// - Parameters:
    ///   - message: The message.
    ///   - audience: Whom it concerns.
    ///   - isReliable: `true` if it must arrive, `false` if it may be lost with a packet.
    mutating func send(_ message: ServerMessage, to audience: Audience, isReliable: Bool)

    /// Sends a message to one player (`unicast`).
    ///
    /// - Parameters:
    ///   - message: The message.
    ///   - player: The player's entity. For any other entity the message is thrown away.
    ///   - isReliable: `true` if it must arrive.
    mutating func send(_ message: ServerMessage, toPlayer player: EntityNumber, isReliable: Bool)

    /// Prints a text for all players (`bprintf`).
    ///
    /// - Parameters:
    ///   - text: The text, with its new line.
    ///   - level: How much it matters. Players choose what they want to see.
    mutating func broadcast(_ text: String, level: PrintLevel)

    /// Prints a text for one player (`cprintf`).
    ///
    /// - Parameters:
    ///   - text: The text, with its new line.
    ///   - player: The player's entity, or `nil` for the server's console.
    ///   - level: How much it matters.
    mutating func print(_ text: String, to player: EntityNumber?, level: PrintLevel)

    // MARK: The console

    /// The console's variables (`cvar`, `cvar_set` and `cvar_forceset`).
    var variables: ConsoleVariables { get set }

    /// The words of the command that the game is asked to carry out (`argc`, `argv` and `args`).
    var commandLine: CommandLine { get }

    /// Leaves a command for the server's console to carry out later (`AddCommandString`).
    ///
    /// - Parameter text: The command, with its new line.
    mutating func addCommand(_ text: String)

    /// Leaves the list of addresses for the host to write to `listip.cfg`, in the folder that the port may write to.
    ///
    /// - Parameter text: The commands that make the list.
    mutating func saveAddressList(_ text: String)
}
