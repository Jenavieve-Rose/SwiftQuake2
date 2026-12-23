// SPDX-License-Identifier: GPL-2.0-or-later
// How a level starts and ends, of id's server/sv_init.c, and Com_DPrintf of qcommon/common.c.
import Quake2Collision
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking

extension ServerEngine {
    /// Forgets the level and the players.
    ///
    /// The variables and the texts that wait for the console stay.
    mutating func reset() {
        var fresh = ServerEngine()
        fresh.variables = variables
        fresh.output = output
        fresh.commandText = commandText
        self = fresh
        phase = .dead
    }

    /// Makes room for a new level, with nothing linked into it but the map.
    ///
    /// - Parameter map: The map.
    mutating func startLevel(on map: CollisionMap) {
        world = ServerWorld(map: map, after: world)
        areas = AreaConnections(map)
        configStrings = ConfigStrings()
    }

    /// Sends the players who are in the map back to the start of joining, because the map changes.
    mutating func restartPlayers() {
        for place in clients.indices {
            if clients[place].phase == .spawned { clients[place].phase = .connected }
            clients[place].hasBody = false
            clients[place].lastFrame = -1
            // The server's time starts again too (bug B-6.7).
            clients[place].connectTime = 0
        }
    }

    // MARK: Texts for the console

    /// Adds a text for the console.
    ///
    /// - Parameter text: The text, with its new line.
    mutating func log(_ text: String) { output += text }

    /// Adds a text for the console that only developers see (`Com_DPrintf`).
    ///
    /// - Parameter text: The text, with its new line.
    mutating func logForDevelopers(_ text: @autoclosure () -> String) {
        if variables[ServerVariables.isDeveloper] { output += text() }
    }

    /// Takes over what the world has to say.
    mutating func collectWorldOutput() {
        output += world.takeOutput()
        let text = world.takeDeveloperOutput()
        if !text.isEmpty { logForDevelopers(text) }
    }
}
