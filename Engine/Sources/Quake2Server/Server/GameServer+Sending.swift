// SPDX-License-Identifier: GPL-2.0-or-later
// SV_SendClientMessages, SV_SendClientDatagram and SV_RateDrop of id's server/sv_send.c.
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking

/// After how many milliseconds a player who is still joining gets an empty packet, so that the connection stays.
private let keepAliveTime: Int32 = 1000

/// What the workers need to make one player's frame.
private struct FrameJob: Sendable {
    /// The player's place in the list.
    let place: Int

    /// The place itself.
    let client: ServerClient

    /// What the game says of the player.
    let player: SharedPlayer?
}

extension GameServer {
    /// Sends every player what belongs to the frame (`SV_SendClientMessages`).
    ///
    /// - Throws: `EngineError` if the level can't go on.
    func sendClientMessages() async throws(EngineError) {
        if engine.phase == .demo || engine.phase == .cinematic || engine.phase == .picture {
            guard let message = try nextDemoMessage() else { return }
            for place in engine.clients.indices where engine.clients[place].phase != .free {
                try dropIfOverflowed(place)
                transmit(message, toPlace: place)
            }
            return
        }
        var first = 0
        while first < engine.clients.count {
            // Dropping a player changes the world for those who come after, but not for those before.
            try dropIfOverflowed(first)
            let next = engine.clients.indices.dropFirst(first + 1).first { hasOverflowed($0) }
            let end = next ?? engine.clients.count
            await sendFrames(toPlaces: first..<end)
            first = end
        }
    }

    /// Returns whether more waits for a player than may.
    ///
    /// - Parameter place: The player's place.
    /// - Returns: `true` if so.
    private func hasOverflowed(_ place: Int) -> Bool {
        engine.clients[place].phase != .free && engine.clients[place].channel.reliable.hasOverflowed
    }

    /// Drops a player for whom too much waits.
    ///
    /// - Parameter place: The player's place.
    /// - Throws: `EngineError` if the level can't go on.
    private func dropIfOverflowed(_ place: Int) throws(EngineError) {
        guard hasOverflowed(place) else { return }
        engine.clients[place].channel.reliable.removeAll()
        engine.clients[place].datagram.removeAll()
        engine.broadcast("\(engine.clients[place].name) overflowed\n", level: .high)
        try dropClient(at: place)
    }

    /// Makes the frames of some players, side by side if `com_parallel` says so, and sends them in the players' order.
    ///
    /// - Parameter places: The places.
    private func sendFrames(toPlaces places: Range<Int>) async {
        var jobs: [FrameJob] = []
        for place in places where engine.clients[place].phase == .spawned && !isOverRate(place) {
            let client = engine.clients[place]
            jobs.append(FrameJob(place: place, client: client, player: engine[player: client.entity]))
        }
        let builder = ClientFrameBuilder(
            scene: FrameScene(
                world: engine.world, areas: engine.areas, entityCount: engine.entityCount, baselines: baselines,
                number: frameNumber, time: time, playerLimit: engine.clients.count,
                sendsAudible: engine.variables[ServerVariables.sendsAudible]))
        let execution = StageExecution(variableValue: engine.variables[ServerVariables.isParallel])
        let outputs = await execution.map(jobs) { builder.build(for: $0.client, player: $0.player) }
        var ready = zip(jobs, outputs).makeIterator()
        var next = ready.next()
        for place in places {
            if let (job, output) = next, job.place == place {
                send(output, toPlace: place)
                next = ready.next()
            } else if engine.clients[place].phase == .connected || engine.clients[place].phase == .zombie {
                let channel = engine.clients[place].channel
                if !channel.reliable.bytes.isEmpty || clock &- channel.lastSent > keepAliveTime {
                    transmit([], toPlace: place)
                }
            }
        }
    }

    /// Sends a player's frame, and keeps it to describe later ones from.
    ///
    /// - Parameters:
    ///   - output: The frame.
    ///   - place: The player's place.
    private func send(_ output: ClientFrameBuilder.Output, toPlace place: Int) {
        let name = engine.clients[place].name
        engine.clients[place].frames[Int(frameNumber) & ClientFrame.mask] = output.frame
        engine.clients[place].suppressedCount = 0
        engine.clients[place].datagram.removeAll()
        if output.leftOutDatagram { engine.log("WARNING: datagram overflowed for \(name)\n") }
        if output.isTooLong { engine.log("WARNING: msg overflowed for \(name)\n") }
        transmit(output.message, toPlace: place)
        engine.clients[place].messageSizes[Int(frameNumber) % ServerClient.rateMessageCount] = output.message.count
    }

    /// Returns whether a player has had as many bytes in the last second as the player wants (`SV_RateDrop`).
    ///
    /// - Parameter place: The player's place.
    /// - Returns: `true` if the frame is to be left out. It has been counted.
    private func isOverRate(_ place: Int) -> Bool {
        let client = engine.clients[place]
        guard client.channel.remoteAddress.host != .loopback, client.messageSizes.reduce(0, +) > client.rate else {
            return false
        }
        engine.clients[place].suppressedCount += 1
        engine.clients[place].messageSizes[Int(frameNumber) % ServerClient.rateMessageCount] = 0
        return true
    }

    /// Sends a player a packet (`Netchan_Transmit`).
    ///
    /// - Parameters:
    ///   - unreliable: What may be lost.
    ///   - place: The player's place.
    func transmit(_ unreliable: [UInt8], toPlace place: Int) {
        let address = engine.clients[place].channel.remoteAddress
        do throws(ReliableOverflowError) {
            let transmission = try engine.clients[place].channel.transmit(unreliable, at: clock)
            if transmission.leftOutUnreliable { engine.log("Netchan_Transmit: dumped unreliable\n") }
            transport.send(transmission.packet, to: address)
        } catch {
            engine.log("\(address.text):Outgoing message overflow\n")
        }
    }
}
