// SPDX-License-Identifier: GPL-2.0-or-later
// SV_ReadPackets, SV_ConnectionlessPacket and the SVC_ functions of id's server/sv_main.c.
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// The place of a player's score among the numbers of the status bar (`STAT_FRAGS`).
private let scoreIndex = 14

extension GameServer {
    /// Takes every packet that has come (`SV_ReadPackets`).
    ///
    /// - Throws: `EngineError` if the level can't go on.
    func readPackets() throws(EngineError) {
        while let datagram = transport.receive() {
            if let payload = ConnectionlessPacket.payload(of: datagram.packet) {
                try answerConnectionless(payload, from: datagram.sender)
                continue
            }
            let owner = engine.clients.indices.first { place in
                engine.clients[place].phase != .free
                    && engine.clients[place].channel.owns(datagram.packet, from: datagram.sender)
            }
            guard let owner else { continue }
            if engine.clients[owner].channel.remoteAddress.port != datagram.sender.port {
                engine.log("SV_ReadPackets: fixing up a translated port\n")
                engine.clients[owner].channel.follow(to: datagram.sender)
            }
            guard case .payload(let payload, _) = engine.clients[owner].channel.receive(datagram.packet, at: clock),
                engine.clients[owner].phase != .zombie
            else { continue }
            engine.clients[owner].lastMessageTime = time
            try execute(payload, fromPlace: owner)
        }
    }

    /// Answers a packet that belongs to no connection (`SV_ConnectionlessPacket`).
    ///
    /// - Parameters:
    ///   - payload: What it says.
    ///   - sender: Where it comes from.
    /// - Throws: `EngineError` if the level can't go on.
    private func answerConnectionless(_ payload: [UInt8], from sender: NetAddress) throws(EngineError) {
        let text = String(latin1: payload.prefix { $0 != 0 && $0 != UInt8(ascii: "\n") })
        let line = CommandLine(text)
        engine.logForDevelopers("Packet \(sender.text) : \(line.name)\n")
        switch line.name {
        case "ping": sendConnectionless("ack", to: sender)
        case "ack": engine.log("Ping acknowledge from \(sender.text)\n")
        case "status": sendConnectionless("print\n\(statusText())", to: sender)
        case "info": answerInfo(version: Int32(cText: line[1]), from: sender)
        case "getchallenge":
            let number = challenges.number(for: sender, at: clock, random: &random)
            sendConnectionless("challenge \(number)", to: sender)
        case "connect": try connect(line, from: sender)
        case "rcon": answerRemoteCommand(line, payload: String(latin1Until0: payload), from: sender)
        default: engine.log("bad connectionless packet from \(sender.text):\n\(text)\n")
        }
    }

    /// Returns the server's settings and its players, as server browsers get them (`SV_StatusString`).
    ///
    /// - Returns: The settings in a line, then a line with score, ping and name for each player, as far as they fit.
    private func statusText() -> String {
        var status = engine.variables.infoString(of: .serverInfo).text + "\n"
        for client in engine.clients where client.phase.isJoined {
            let line = "\(score(of: client)) \(client.ping) \"\(client.name)\"\n"
            guard status.unicodeScalars.count + line.unicodeScalars.count < MessageLimits.reliableSize else { break }
            status += line
        }
        return status
    }

    /// Returns a player's score.
    ///
    /// - Parameter client: The player.
    /// - Returns: The number that the status bar shows, or 0 before the game has set the player up.
    func score(of client: ServerClient) -> Int16 {
        engine[player: client.entity]?.state.statistics[scoreIndex] ?? 0
    }

    /// Answers a search for servers, unless this is a game for one (`SVC_Info`).
    ///
    /// - Parameters:
    ///   - version: The protocol of who asks.
    ///   - sender: Who asks.
    private func answerInfo(version: Int32, from sender: NetAddress) {
        guard engine.clients.count != 1 else { return }
        let name = engine.variables[ServerVariables.hostName]
        let answer: String
        if version == ProtocolVersion.current.rawValue {
            let count = engine.clients.count { $0.phase.isJoined }
            let players = "\("\(count)".padded(to: 2))/\("\(engine.clients.count)".padded(to: 2))"
            answer = "\(name.padded(to: 16)) \(levelName.padded(to: 8)) \(players)\n"
        } else {
            answer = "\(name): wrong version\n"
        }
        sendConnectionless("info\n\(answer.cut(to: 63))", to: sender)
    }

    /// Looks at a command for the console that came over the network (`SVC_RemoteCommand`).
    ///
    /// - Parameters:
    ///   - line: The packet's words: `rcon`, the password and the command.
    ///   - payload: The whole packet.
    ///   - sender: Where it comes from.
    private func answerRemoteCommand(_ line: CommandLine, payload: String, from sender: NetAddress) {
        let password = engine.variables[ServerVariables.remotePassword]
        guard !password.isEmpty, line[1] == password else {
            engine.log("Bad rcon from \(sender.text):\n\(payload)\n")
            reply("Bad rcon_password.\n", to: sender)
            return
        }
        engine.log("Rcon from \(sender.text):\n\(payload)\n")
        ask(.remoteCommand(line.arguments.dropFirst(2).map { "\($0) " }.joined(), sender))
    }
}

extension String {
    /// Returns the text with spaces in front, as `%16s` prints it.
    ///
    /// - Parameter width: The fewest characters.
    /// - Returns: The text, longer if it was already.
    func padded(to width: Int) -> String {
        String(repeating: " ", count: max(0, width - unicodeScalars.count)) + self
    }

    /// Returns the text with spaces behind it.
    ///
    /// - Parameter width: The fewest characters.
    /// - Returns: The text, longer if it was already.
    func filled(to width: Int) -> String {
        self + String(repeating: " ", count: max(0, width - unicodeScalars.count))
    }
}
