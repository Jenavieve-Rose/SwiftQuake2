// SPDX-License-Identifier: GPL-2.0-or-later
// server_static_t of id's server/server.h, and SV_Init of sv_main.c.
public import Quake2Commands
public import Quake2FileSystem
import Quake2Foundation
public import Quake2Game
public import Quake2Networking

/// The actor on which the server and the game run (design doc, section 6.1).
@globalActor
public actor ServerActor {
    /// The one server actor.
    public static let shared = ServerActor()
}

/// What the host has to do for the server, in the order in which it was asked.
///
/// ```swift
/// for request in server.takeRequests() {
///     if case .run(let text) = request { interpreter.append(text) }
/// }
/// ```
public enum ServerRequest: Sendable, Hashable {
    /// Leave commands for the console, each with its new line (`Cbuf_AddText`).
    case run(String)

    /// Put the waiting commands aside until a player has entered the map (`Cbuf_CopyToDefer`).
    case deferCommands

    /// Bring back the commands that were put aside (`Cbuf_InsertFromDefer`).
    case restoreCommands

    /// Draw the picture that says that a map is loading (`SCR_BeginLoadingPlaque`).
    case showLoading

    /// End the connection that the program's own client has to another server (`CL_Drop`).
    case dropClient

    /// Open the network for other players, or close it (`NET_Config`).
    case openNetwork(Bool)

    /// Write the operator's list of addresses to `WritablePath.addressList(in:)` (`SVCmd_WriteIP_f`).
    case writeAddressList(String)

    /// Run a command that came over the network with the right password, and send what it prints to the address
    /// with ``GameServer/reply(_:to:)`` (`SVC_RemoteCommand`).
    case remoteCommand(String, NetAddress)
}

/// A server with its game (`svs` and `sv`).
///
/// The host gives it packets through a transport, lets time pass with ``advance(by:at:)``, and runs the operator's
/// commands with ``run(_:_:)``. If either throws, the level can't go on, and the host ends it with
/// ``shutDown(message:reconnects:)`` and the error's farewell.
///
/// The host makes one call at a time, and waits for it before the next one.
///
/// ```swift
/// let server = GameServer(files: files, transport: transport) { BaseGame() }
/// try await server.run(.map, CommandLine("map base1"))
/// try await server.advance(by: 100, at: clock.now)
/// ```
@ServerActor
public final class GameServer<Game: GameModule> {
    /// Where the maps and demos are found.
    public var files: GameFileSystem

    /// What carries the packets.
    let transport: any DatagramTransport

    /// Makes the game anew for each start, as retail loaded its library again.
    let makeGame: @Sendable () -> Game

    /// The running game, or `nil`.
    var game: Game?

    /// The level with its players.
    var engine = ServerEngine()

    /// What the host has to do.
    private var requests: [ServerRequest] = []

    /// The server's own random numbers.
    ///
    /// They go on when a game ends.
    var random = GameRandom()

    /// A Boolean value that indicates whether a game has been started (`svs.initialized`).
    var isRunning = false

    /// The host's clock at the current call, in milliseconds (`curtime`).
    var clock: Int32 = 0

    /// How long the map has run, in milliseconds.
    ///
    /// It never gets far from ``levelTime`` (`svs.realtime`).
    var time: Int32 = 0

    /// A number that is another for each map (`svs.spawncount`).
    var spawnCount: Int32 = 0

    /// The numbers that players have to show before they may join.
    var challenges = ChallengeList()

    /// The map's name, or the name of the film, the picture or the demo (`sv.name`).
    var levelName = ""

    /// The number of the current frame (`sv.framenum`).
    public internal(set) var frameNumber: Int32 = 0

    /// The game's time in milliseconds (`sv.time`).
    var levelTime: Int32 = 0

    /// What stood behind the command that led to the level, for the saved game (`mapcmd`).
    var mapCommand = ""

    /// A Boolean value that indicates whether only this Mac may join, to watch a demo (`sv.attractloop`).
    var isAttractLoop = false

    /// What each entity is like when it comes into view.
    var baselines = EntityBaselines()

    /// The recorded game that is shown, or `nil`.
    var demo: DemoReader?

    /// The file that the game is recorded to, or `nil`.
    var recording: WritablePath?

    /// Creates a server that isn't running yet (`SV_Init`).
    ///
    /// - Parameters:
    ///   - files: Where the maps and demos are found.
    ///   - transport: What carries the packets.
    ///   - makeGame: Makes a new game.
    public init(
        files: GameFileSystem, transport: any DatagramTransport, makeGame: @escaping @Sendable () -> Game
    ) {
        self.files = files
        self.transport = transport
        self.makeGame = makeGame
        ServerVariables.register(in: &engine.variables)
    }

    /// The console's variables.
    ///
    /// The host puts them back after it has run commands of its own.
    public var variables: ConsoleVariables {
        get { engine.variables }
        set {
            engine.variables = newValue
            engine.variables.isServerRunning = engine.phase != .dead
        }
    }

    /// How far the level is.
    public var phase: ServerPhase { engine.phase }

    /// Returns what the console has to show since the last call, and forgets it.
    ///
    /// - Returns: The text with its new lines.
    public func takeOutput() -> String {
        defer { engine.output = "" }
        return engine.output
    }

    /// Returns what the host has to do since the last call, and forgets it.
    ///
    /// - Returns: The requests in their order.
    public func takeRequests() -> [ServerRequest] {
        defer { requests = [] }
        return requests
    }

    /// Asks the host for something.
    ///
    /// - Parameter request: What to do.
    func ask(_ request: ServerRequest) {
        requests.append(request)
    }

    // MARK: The game

    /// Loads the game anew and starts it (`SV_InitGameProgs`).
    ///
    /// - Throws: `EngineError` if it can't start.
    func startGame() throws(EngineError) {
        stopGame()
        game = makeGame()
        try callGame { (game, engine) throws(EngineError) in try game.start(in: &engine) }
    }

    /// Ends the game (`SV_ShutdownGameProgs`).
    func stopGame() {
        guard var last = game.take() else { return }
        last.shutDown(in: &engine)
        _ = engine.takeFailure()
        passOnCommands()
    }

    /// Calls one of the game's functions, and passes on what it left.
    ///
    /// - Parameter body: The call. It isn't made without a game.
    /// - Returns: What the function returned, or `nil` without a game.
    /// - Throws: `EngineError` if the game ended the level, or asked for something that can't be.
    @discardableResult
    func callGame<Value>(
        _ body: (inout Game, inout ServerEngine) throws(EngineError) -> Value
    ) throws(EngineError) -> Value? {
        guard var current = game.take() else { return nil }
        defer {
            game = current
            passOnCommands()
        }
        let value: Value
        do {
            value = try body(&current, &engine)
        } catch .drop(let message) {
            // PF_error of sv_game.c, whose buffer a long message overran (bug B-6.2).
            throw .drop("Game Error: \(message.cut(to: ServerEngine.printLimit))")
        }
        if let failure = engine.takeFailure() { throw failure }
        return value
    }

    /// Passes the commands and texts that the game left on to the host.
    private func passOnCommands() {
        engine.collectWorldOutput()
        if let list = engine.addressList {
            ask(.writeAddressList(list))
            engine.addressList = nil
        }
        guard !engine.commandText.isEmpty else { return }
        ask(.run(engine.commandText))
        engine.commandText = ""
    }

    // MARK: Sending without a connection

    /// Sends a text to an address that needn't be a player's (`Netchan_OutOfBandPrint`).
    ///
    /// - Parameters:
    ///   - text: The text, whose first word says what it is.
    ///   - address: Where it goes.
    func sendConnectionless(_ text: String, to address: NetAddress) {
        transport.send(ConnectionlessPacket.packet(with: text.latin1Bytes), to: address)
    }

    /// Sends what a command printed to whoever sent the command over the network (`SV_FlushRedirect`).
    ///
    /// - Parameters:
    ///   - text: What it printed.
    ///   - address: Where the command came from.
    public func reply(_ text: String, to address: NetAddress) {
        sendConnectionless("print\n\(text)", to: address)
    }
}
