// SPDX-License-Identifier: GPL-2.0-or-later
// SVC_DirectConnect and SV_UserinfoChanged of id's server/sv_main.c.
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// The most characters of a player's settings.
private let userInfoLimit = 511

extension GameServer {
    /// Answers a request to join (`SVC_DirectConnect`).
    ///
    /// - Parameters:
    ///   - line: The words: `connect`, the protocol, the client's number for itself, the challenge and the settings.
    ///   - sender: Who asks.
    /// - Throws: `EngineError` if the level can't go on.
    func connect(_ line: CommandLine, from sender: NetAddress) throws(EngineError) {
        engine.logForDevelopers("SVC_DirectConnect ()\n")
        let version = Int32(cText: line[1])
        guard version == ProtocolVersion.current.rawValue else {
            sendConnectionless("print\nServer is version 3.19.\n", to: sender)
            engine.logForDevelopers("    rejected connect from version \(version)\n")
            return
        }
        let clientPort = UInt16(truncatingIfNeeded: Int32(cText: line[2]))
        guard var userInfo = settings(from: line[4], of: sender) else {
            refuse(sender, because: "Connection refused.")
            return
        }
        guard mayAsk(sender, challenge: Int32(cText: line[3])) else { return }
        guard let place = place(for: sender, clientPort: clientPort) else { return }

        let player = engine.clients[place].entity
        let hadBody = engine.clients[place].hasBody
        engine.clients[place] = ServerClient(entity: player)
        let isWelcome = try callGame { (game, engine) throws(EngineError) in
            try game.connect(player, userInfo: &userInfo, in: &engine)
        }
        guard isWelcome ?? false else {
            let reason = userInfo["rejmsg"].map { $0.isEmpty ? "" : "\($0)\n" } ?? ""
            refuse(sender, because: "\(reason)Connection refused.")
            engine.logForDevelopers("Game rejected a connection.\n")
            // id's server left the body of a player who was in the game standing there (bugs B-6.8 and B-6.24).
            if hadBody {
                try callGame { (game, engine) throws(EngineError) in try game.disconnect(player, in: &engine) }
            }
            return
        }
        try takeUserInfo(userInfo, ofPlace: place)
        sendConnectionless("client_connect", to: sender)
        engine.clients[place].channel = NetChannel(as: .server, to: sender, clientPort: clientPort, at: clock)
        engine.clients[place].phase = .connected
        engine.clients[place].hasBody = hadBody
        engine.clients[place].lastMessageTime = time
        engine.clients[place].connectTime = time
    }

    /// Reads a player's settings, and puts the player's real address into them, by which the game bans.
    ///
    /// id's server did so only when a player joined, and a second address could hide the real one (bug B-6.25).
    ///
    /// - Parameters:
    ///   - text: The settings as the player sent them.
    ///   - sender: The player's address.
    /// - Returns: The settings, or `nil` if the address can't be put where the game finds it.
    func settings(from text: String, of sender: NetAddress) -> InfoString? {
        var userInfo = InfoString(text: text.cut(to: userInfoLimit))
        do throws(InfoStringError) {
            try userInfo.set(sender.text, forKey: "ip")
        } catch {
            engine.log(error.message)
            return nil
        }
        return userInfo["ip"] == sender.text ? userInfo : nil
    }

    /// Tells someone that the request to join was refused.
    ///
    /// - Parameters:
    ///   - address: Who asked.
    ///   - reason: What the console there shows.
    private func refuse(_ address: NetAddress, because reason: String) {
        sendConnectionless("print\n\(reason)\n", to: address)
    }

    /// Returns whether someone may ask to join: anyone on this Mac, and others with the number that was sent to them.
    ///
    /// - Parameters:
    ///   - sender: Who asks.
    ///   - challenge: The number that the request shows.
    /// - Returns: `false` if not. The answer has been sent.
    private func mayAsk(_ sender: NetAddress, challenge: Int32) -> Bool {
        guard sender.host != .loopback else { return true }
        if isAttractLoop {
            engine.log("Remote connect in attract loop.  Ignored.\n")
            refuse(sender, because: "Connection refused.")
            return false
        }
        let number = challenges.number(sentTo: sender)
        if number != challenge {
            refuse(sender, because: number == nil ? "No challenge for address." : "Bad challenge.")
        }
        return number == challenge
    }

    /// Finds the place for someone who joins: the one that the same client has already, or a free one.
    ///
    /// - Parameters:
    ///   - sender: Who joins.
    ///   - clientPort: The client's number for itself.
    /// - Returns: The place, or `nil` if there is none, or the client asks again too soon.
    private func place(for sender: NetAddress, clientPort: UInt16) -> Int? {
        let known = engine.clients.firstIndex { client in
            let channel = client.channel
            return client.phase != .free && channel.remoteAddress.host == sender.host
                && (channel.clientPort == clientPort || channel.remoteAddress.port == sender.port)
        }
        if let known {
            let wait = engine.variables[ServerVariables.reconnectLimit] &* 1000
            if sender.host != .loopback, time &- engine.clients[known].connectTime < wait {
                engine.logForDevelopers("\(sender.text):reconnect rejected : too soon\n")
                return nil
            }
            engine.log("\(sender.text):reconnect\n")
            return known
        }
        guard let free = engine.clients.firstIndex(where: { $0.phase == .free }) else {
            refuse(sender, because: "Server is full.")
            engine.logForDevelopers("Rejected a connection.\n")
            return nil
        }
        return free
    }

    /// Takes over a player's settings, after the game has looked at them (`SV_UserinfoChanged`).
    ///
    /// - Parameters:
    ///   - userInfo: The settings.
    ///   - place: The player's place.
    /// - Throws: `EngineError` if the level can't go on.
    func takeUserInfo(_ userInfo: InfoString, ofPlace place: Int) throws(EngineError) {
        var userInfo = userInfo
        let player = engine.clients[place].entity
        try callGame { (game, engine) throws(EngineError) in try game.update(&userInfo, of: player, in: &engine) }
        engine.clients[place].userInfo = userInfo
        engine.clients[place].name = Self.plainName(userInfo["name"] ?? "")
        engine.clients[place].rate = 5000
        if let rate = userInfo["rate"], !rate.isEmpty {
            engine.clients[place].rate = Int(min(max(Int32(cText: rate), 100), 15000))
        }
        if let level = userInfo["msg"], !level.isEmpty { engine.clients[place].messageLevel = Int32(cText: level) }
    }

    /// Returns a player's name for the console.
    ///
    /// id's server cleared the top bit of each letter, which could make a new line of it, so that players could forge
    /// lines in the console (bug B-6.19).
    ///
    /// - Parameter name: The name as the player gave it.
    /// - Returns: At most 31 plain characters, without control characters and quotation marks.
    private static func plainName(_ name: String) -> String {
        let plain = name.latin1Bytes.prefix(31).map { $0 & 127 }
        return String(latin1: plain.filter { 32..<127 ~= $0 && $0 != UInt8(ascii: "\"") })
    }
}
