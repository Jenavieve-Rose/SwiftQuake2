// SPDX-License-Identifier: GPL-2.0-or-later
// The console variables of id's server/sv_main.c.
import Quake2Commands
import Quake2Foundation

/// The console variables that the server reads.
///
/// ```swift
/// if engine.variables[ServerVariables.deathmatch] { … }
/// ```
enum ServerVariables {
    /// The password for commands over the network.
    ///
    /// Nobody can send any while it is empty.
    static let remotePassword = VariableReference<String>("rcon_password", default: "")

    /// Whether the players fight each other.
    static let deathmatch = VariableReference<Bool>("deathmatch", default: "0", flags: .latch)

    /// Whether the players fight the monsters together.
    static let cooperative = VariableReference<Bool>("coop", default: "0", flags: .latch)

    /// How many can play.
    static let playerLimit = VariableReference<Int32>("maxclients", default: "1", flags: [.serverInfo, .latch])

    /// The server's name.
    static let hostName = VariableReference<String>("hostname", default: "noname", flags: [.serverInfo, .archive])

    /// After how many seconds without a packet a player is dropped.
    static let timeout = VariableReference<Float>("timeout", default: "125")

    /// How many seconds a place stays taken after its player has left.
    static let zombieTime = VariableReference<Float>("zombietime", default: "2")

    /// Whether the console says when the clock is put right.
    static let showsClamp = VariableReference<Bool>("showclamp", default: "0")

    /// Whether the game stands still.
    static let isPaused = VariableReference<Bool>("paused", default: "0")

    /// Whether frames follow each other as fast as they can.
    static let isTimeDemo = VariableReference<Bool>("timedemo", default: "0")

    /// Whether a player who moves for longer than time has passed is stopped.
    static let enforcesTime = VariableReference<Bool>("sv_enforcetime", default: "0")

    /// Whether players can steer in the air in a deathmatch.
    static let airAcceleration = VariableReference<Float>("sv_airaccelerate", default: "0", flags: .latch)

    /// How many seconds must pass before the same address may join again.
    static let reconnectLimit = VariableReference<Int32>("sv_reconnect_limit", default: "3", flags: .archive)

    /// Whether the program is only a server.
    static let isDedicated = VariableReference<Bool>("dedicated", default: "0", flags: .writeProtected)

    /// Whether messages for developers are shown.
    static let isDeveloper = VariableReference<Bool>("developer", default: "0")

    /// Whether closed doors between areas are ignored.
    static let ignoresAreas = VariableReference<Bool>("map_noareas", default: "0")

    /// Whether something that only makes a sound is sent to everyone who could hear it.
    ///
    /// With 0 it is sent only to those who could see it, as in the retail game. This variable is the port's own.
    static let sendsAudible = VariableReference<Bool>("sv_audiblesounds", default: "1")

    /// Which map comes after a film, a picture or a demo, as a command.
    static let nextServer = VariableReference<String>("nextserver", default: "")

    /// The game's folder as clients are told.
    static let gameFolder = VariableReference<String>("gamedir", default: "")

    /// Whether the frames of several players are made at once.
    static let isParallel = VariableReference<Float>(StageExecution.variableName, default: "1")

    /// The variables that only the game or a later phase reads, with id's defaults.
    private static let others: [VariableReference<String>] = [
        VariableReference("skill", default: "1"),
        VariableReference("dmflags", default: "16", flags: .serverInfo),
        VariableReference("fraglimit", default: "0", flags: .serverInfo),
        VariableReference("timelimit", default: "0", flags: .serverInfo),
        VariableReference("cheats", default: "0", flags: [.serverInfo, .latch]),
        VariableReference("protocol", default: "34", flags: [.serverInfo, .writeProtected]),
    ]

    /// The variables about downloads, which Phase 17 reads.
    private static let downloads: [VariableReference<String>] = [
        VariableReference("allow_download", default: "0", flags: .archive),
        VariableReference("allow_download_players", default: "0", flags: .archive),
        VariableReference("allow_download_models", default: "1", flags: .archive),
        VariableReference("allow_download_sounds", default: "1", flags: .archive),
        VariableReference("allow_download_maps", default: "1", flags: .archive),
        VariableReference("sv_noreload", default: "0"),
        VariableReference("public", default: "0"),
    ]

    /// The settings that a saved game keeps: those that only a new game takes over (`SV_WriteServerFile`).
    ///
    /// id's file held every variable of that kind, and set whatever it found when it was read (bug B-9.19). The game's
    /// folder isn't among them, since a saved game lies in it.
    static let savedNames = [
        "skill", "deathmatch", "coop", "maxclients", "maxentities", "cheats", "sv_airaccelerate",
    ]

    /// Creates the variables in id's order, which is that of the server's info string.
    ///
    /// - Parameter variables: The console's variables.
    static func register(in variables: inout ConsoleVariables) {
        variables.register(remotePassword)
        variables.register(others[0])
        variables.register(deathmatch)
        variables.register(cooperative)
        for other in others.dropFirst() { variables.register(other) }
        variables.register(playerLimit)
        variables.register(hostName)
        variables.register(timeout)
        variables.register(zombieTime)
        variables.register(showsClamp)
        variables.register(isPaused)
        variables.register(isTimeDemo)
        variables.register(enforcesTime)
        for download in downloads { variables.register(download) }
        variables.register(airAcceleration)
        variables.register(reconnectLimit)
        variables.register(sendsAudible)
    }
}
