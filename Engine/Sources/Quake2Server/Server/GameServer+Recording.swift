// SPDX-License-Identifier: GPL-2.0-or-later
// SV_ServerRecord_f and SV_ServerStop_f of id's server/sv_ccmds.c, and SV_RecordDemoMessage of sv_ents.c.
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// What tells a server's own recording from a player's, where a client looks for `isRecorded`.
private let serverRecording: UInt8 = 2

extension GameServer {
    /// Starts to record everything in the level, for programs that put demos together (`SV_ServerRecord_f`).
    ///
    /// - Parameter line: The command, with the demo's name.
    func startRecording(_ line: CommandLine) {
        guard line.arguments.count == 2 else { return engine.log("serverrecord <demoname>\n") }
        guard recording == nil else { return engine.log("Already recording.\n") }
        guard engine.phase == .playing else { return engine.log("You must be in a level to record.\n") }
        do throws(WriteError) {
            let path = try WritablePath.demo(named: line[1], in: files.game)
            engine.log("recording to \(path.text).\n")
            guard let location = files.folders.writable else { return engine.log("ERROR: couldn't open.\n") }
            try location.write(Self.withLength(signOnMessage()), to: path)
            recording = path
            engine.recordedMessages = []
        } catch {
            engine.log("ERROR: couldn't open. \(error)\n")
        }
    }

    /// Ends the recording (`SV_ServerStop_f`).
    func stopRecording() {
        guard recording != nil else { return engine.log("Not doing a serverrecord.\n") }
        recording = nil
        engine.recordedMessages = nil
        engine.log("Recording completed.\n")
    }

    /// Adds the frame to the recording: every entity, described from nothing, and the messages for everyone
    /// (`SV_RecordDemoMessage`).
    ///
    /// id's buffer for the messages ended the program when it was full (bug B-6.12). There is no limit here.
    func recordFrame() {
        guard let recording, let location = files.folders.writable else { return }
        var writer = MessageWriter(capacity: .max)
        writer.write(ServerMessage.Kind.frame.rawValue)
        writer.write(frameNumber)
        writer.write(ServerMessage.Kind.entities.rawValue)
        let nothing = EntityState(number: .world)
        for index in 1..<max(engine.entityCount, 1) {
            guard let number = EntityNumber(index), engine[number].isInUse, !engine[number].flags.contains(.hidden)
            else { continue }
            var state = engine[number].state
            state.number = number
            guard state.isWorthBaseline || state.event != .none else { continue }
            if let delta = EntityDelta(from: nothing, to: state, isNew: true) { writer.write(.changed(delta)) }
        }
        writer.write(Int16(0))
        writer.write(contentsOf: engine.recordedMessages ?? [])
        engine.recordedMessages = []
        do throws(WriteError) {
            try location.append(Self.withLength(writer.bytes), to: recording)
        } catch {
            engine.log("The recording ends: \(error)\n")
            self.recording = nil
            engine.recordedMessages = nil
        }
    }

    /// Returns the message at the start of a recording: which map it is, and every text of the level.
    ///
    /// - Returns: The message.
    private func signOnMessage() -> [UInt8] {
        var writer = MessageWriter(capacity: .max)
        writer.write(ServerMessage.Kind.serverData.rawValue)
        writer.write(ProtocolVersion.current.rawValue)
        writer.write(spawnCount)
        writer.write(serverRecording)
        writer.write(engine.variables[ServerVariables.gameFolder])
        writer.write(Int16(-1))
        writer.write(engine.configStrings[.mapName])
        for position in 0..<ConfigStringIndex.count {
            guard let index = ConfigStringIndex(rawValue: position), !engine.configStrings.isEmpty(index) else {
                continue
            }
            writer.write(.configString(index, engine.configStrings[index]))
        }
        return writer.bytes
    }

    /// Returns a message as it stands in a demo, behind its length.
    ///
    /// - Parameter message: The message.
    /// - Returns: The bytes.
    private static func withLength(_ message: [UInt8]) -> [UInt8] {
        var writer = MessageWriter(capacity: .max)
        writer.write(Int32(message.count))
        return writer.bytes + message
    }
}
