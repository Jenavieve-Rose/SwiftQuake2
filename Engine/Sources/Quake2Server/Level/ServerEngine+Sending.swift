// SPDX-License-Identifier: GPL-2.0-or-later
// SV_Multicast, SV_StartSound and the prints of id's server/sv_send.c and sv_game.c.
import Quake2Assets
import Quake2Collision
import Quake2Commands
import Quake2Foundation
public import Quake2Game
public import Quake2Networking

extension ServerEngine {
    /// Sends a message to the players it concerns (`multicast`).
    ///
    /// - Parameters:
    ///   - message: The message.
    ///   - audience: Whom it concerns.
    ///   - isReliable: `true` if it must arrive, `false` if it may be lost with a packet.
    public mutating func send(_ message: ServerMessage, to audience: Audience, isReliable: Bool) {
        var writer = MessageWriter()
        writer.write(message)
        recordedMessages?.append(contentsOf: writer.bytes)
        switch audience {
        case .everyone: send(writer.bytes, isReliable: isReliable) { _ in true }
        case .withinSight(let point): send(writer.bytes, from: point, by: .sight, isReliable: isReliable)
        case .withinHearing(let point): send(writer.bytes, from: point, by: .hearing, isReliable: isReliable)
        }
    }

    /// Sends a message to the players who notice something at a point.
    ///
    /// - Parameters:
    ///   - bytes: The message.
    ///   - point: The point.
    ///   - sense: How it is noticed.
    ///   - isReliable: `true` if it must arrive.
    private mutating func send(
        _ bytes: [UInt8], from point: SIMD3<Float>, by sense: BSPVisibility.Sense, isReliable: Bool
    ) {
        let map = world.map
        let source = map.leafs[map.leaf(at: point)]
        let clusters = map.clusters(from: source.cluster, by: sense)
        let places = clients.map { map.leafs[map.leaf(at: world[$0.entity].state.origin)] }
        let areas = areas
        send(bytes, isReliable: isReliable) { place in
            // Someone inside solid rock is in no cluster, and gets nothing (bug B-6.20).
            guard let cluster = places[place].cluster else { return false }
            return areas.areConnected(source.area, places[place].area) && clusters.contains(cluster)
        }
    }

    /// Sends a message to some of the players.
    ///
    /// Those who aren't in the map yet get only what must arrive.
    ///
    /// - Parameters:
    ///   - bytes: The message.
    ///   - isReliable: `true` if it must arrive.
    ///   - isConcerned: Returns whether the player in a place gets it.
    private mutating func send(_ bytes: [UInt8], isReliable: Bool, isConcerned: (Int) -> Bool) {
        for place in clients.indices {
            let phase = clients[place].phase
            guard phase == .spawned || (phase == .connected && isReliable), isConcerned(place) else { continue }
            clients[place].write(bytes, isReliable: isReliable)
        }
    }

    /// Sends a message to one player (`unicast`).
    ///
    /// - Parameters:
    ///   - message: The message.
    ///   - player: The player's entity. For any other entity the message is thrown away.
    ///   - isReliable: `true` if it must arrive.
    public mutating func send(_ message: ServerMessage, toPlayer player: EntityNumber, isReliable: Bool) {
        guard let place = place(of: player) else { return }
        var writer = MessageWriter()
        if case .centerPrint(let text) = message {
            writer.write(.centerPrint(text.cut(to: Self.printLimit)))
        } else {
            writer.write(message)
        }
        clients[place].write(writer.bytes, isReliable: isReliable)
    }

    // MARK: Prints

    /// Prints a text for all players (`bprintf`).
    ///
    /// - Parameters:
    ///   - text: The text, with its new line.
    ///   - level: How much it matters. Players choose what they want to see.
    public mutating func broadcast(_ text: String, level: PrintLevel) {
        let text = text.cut(to: Self.broadcastLimit)
        if variables[ServerVariables.isDedicated] {
            output += String(latin1: text.latin1Bytes.prefix(Self.printLimit).map { $0 & 127 })
        }
        for place in clients.indices where clients[place].phase == .spawned {
            guard Int32(level.rawValue) >= clients[place].messageLevel else { continue }
            clients[place].channel.reliable.write(.print(level, text))
        }
    }

    /// The most letters of a text for all players: the size of id's buffer less the zero.
    private static let broadcastLimit = 2047

    /// Prints a text for one player (`cprintf`).
    ///
    /// - Parameters:
    ///   - text: The text, with its new line.
    ///   - player: The player's entity, or `nil` for the server's console.
    ///   - level: How much it matters.
    public mutating func print(_ text: String, to player: EntityNumber?, level: PrintLevel) {
        guard let player else {
            output += text.cut(to: Self.printLimit)
            return
        }
        guard let place = place(of: player) else {
            fail("cprintf to a non-client")
            return
        }
        clients[place].print(text, level: level)
    }

    // MARK: Sounds

    /// Starts a sound for all who can hear it (`sound` and `positioned_sound`).
    ///
    /// - Parameter request: The sound, and where it comes from.
    public mutating func play(_ request: SoundRequest) {
        let volume = checked(request.volume, "volume", limit: 1)
        let attenuation = checked(request.attenuation, "attenuation", limit: 4)
        let delay = checked(request.delay, "timeofs", limit: 0.255)
        let entity = world[request.entity]
        let isBrushModel = entity.solidity == .brushModel
        var origin = entity.state.origin
        if isBrushModel {
            // The model's own origin is often far away, so the middle of its box counts.
            let middle = SIMD3<Double>(entity.box.minimum + entity.box.maximum) * 0.5
            origin = SIMD3<Float>(SIMD3<Double>(origin) + middle)
        }
        origin = request.origin ?? origin
        let isPlaced = request.origin != nil || isBrushModel || entity.flags.contains(.hidden)
        let message = SoundMessage(
            sound: request.sound, volume: volume == 1 ? nil : volume,
            // A fade of 4 doesn't fit into the byte; id's server sent it as 0 (bug B-6.10).
            attenuation: attenuation == 1 ? nil : min(attenuation, 255.0 / 64),
            delay: delay == 0 ? nil : UInt8(Int32(truncatingLikeX86: Double(delay * 1000))),
            source: .init(entity: request.entity, channel: UInt8(request.channel.rawValue & 7)),
            position: isPlaced ? origin : nil)
        let isForEveryone = request.channel.contains(.toEveryone) || attenuation == 0
        send(
            .sound(message), to: isForEveryone ? .everyone : .withinHearing(of: origin),
            isReliable: request.channel.contains(.reliable))
    }

    /// Brings a number of a sound into its range (bug B-6.9).
    ///
    /// - Parameters:
    ///   - value: The number.
    ///   - name: What the message calls it.
    ///   - limit: The largest allowed.
    /// - Returns: The number, or the nearest one in the range.
    private mutating func checked(_ value: Float, _ name: String, limit: Float) -> Float {
        if value >= 0, value <= limit { return value }
        output += "SV_StartSound: \(name) = \(value.fixedPointText)\n"
        return value > limit ? limit : 0
    }
}
