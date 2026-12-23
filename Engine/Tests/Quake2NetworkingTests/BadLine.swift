// SPDX-License-Identifier: GPL-2.0-or-later
// The seeded line of the reference's network_channel.c.
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport

/// Three clients and a server on a line that loses, repeats and reorders their packets.
///
/// The first two clients share an address, and the first and the third a port number of their own, so the server
/// has to look at both.
///
/// ```swift
/// var line = BadLine(seed: 0x5300)
/// line.step()
/// ```
struct BadLine {
    /// How many packets can wait on their way.
    private static let held = 4

    /// The last byte of each client's address, and the number that it calls its port.
    private static let clients: [(host: UInt8, number: UInt16)] = [(1, 1000), (1, 2000), (2, 1000)]

    /// The source of every choice.
    private var generator: SeededGenerator

    /// The time in milliseconds.
    private var time: Int32 = 0

    /// The port from which each client's packets come.
    private var ports: [UInt16] = [27901, 27902, 27903]

    /// The clients' ends.
    private var clientEnds: [NetChannel] = []

    /// The server's ends.
    private var serverEnds: [NetChannel] = []

    /// The packets on their way, by client and direction.
    private var waiting = [[[UInt8]]](repeating: [], count: clients.count * 2)

    /// What every step left behind.
    private(set) var digest = CaptureDigest()

    /// How many packets were sent.
    private(set) var packets = 0

    /// How many of them were taken.
    private(set) var accepted = 0

    /// How many connections ended because too much waited.
    private(set) var failures = 0

    /// Connects the clients.
    ///
    /// - Parameter seed: The seed of every choice.
    init(seed: UInt64) {
        generator = SeededGenerator(seed: seed)
        for client in Self.clients.indices {
            clientEnds.append(clientEnd(client))
            serverEnds.append(serverEnd(client))
        }
    }

    /// Returns where a client's packets come from.
    ///
    /// - Parameter client: The client.
    /// - Returns: The address.
    private func address(of client: Int) -> NetAddress {
        NetAddress(host: .ipv4(10, 0, 0, Self.clients[client].host), port: ports[client])
    }

    /// Returns a new end for a client.
    ///
    /// - Parameter client: The client.
    /// - Returns: The end.
    private func clientEnd(_ client: Int) -> NetChannel {
        NetChannel(as: .client, to: .loopback, clientPort: Self.clients[client].number, at: time)
    }

    /// Returns a new end for the server.
    ///
    /// - Parameter client: The client that it leads to.
    /// - Returns: The end.
    private func serverEnd(_ client: Int) -> NetChannel {
        NetChannel(as: .server, to: address(of: client), clientPort: Self.clients[client].number, at: time)
    }

    /// Adds everything that a channel knows (`add_channel`).
    ///
    /// - Parameter channel: The channel.
    private mutating func add(_ channel: NetChannel) {
        digest.add(channel.remoteAddress == .loopback ? 0 : Int(channel.remoteAddress.port))
        digest.add(channel.dropped)
        digest.add(channel.lastReceived)
        digest.add(channel.lastSent)
        digest.add(Int(channel.incomingSequence))
        digest.add(Int(channel.acknowledgedSequence))
        digest.add(channel.acknowledgedReliable)
        digest.add(channel.incomingReliable)
        digest.add(Int(channel.outgoingSequence))
        digest.add(channel.outgoingReliable)
        digest.add(Int(channel.reliableSequence))
        digest.add(channel.reliable.bytes.count)
        digest.add(channel.unacknowledged.count)
    }

    /// Returns bytes from the generator.
    ///
    /// - Parameter count: How many.
    /// - Returns: The bytes.
    private mutating func bytes(_ count: Int) -> [UInt8] {
        (0..<count).map { _ in UInt8(truncatingIfNeeded: generator.next()) }
    }

    /// Lets someone send a packet, with new data or without.
    mutating func step() {
        let client = generator.number(below: 3)
        let isToClient = generator.number(below: 2) != 0
        var channel = isToClient ? serverEnds[client] : clientEnds[client]
        time += Int32(generator.number(below: 40))
        if generator.number(below: 3) == 0 {
            let isShort = generator.number(below: 20) != 0
            let data = bytes(1 + generator.number(below: isShort ? 300 : 1384))
            channel.reliable.write(contentsOf: data)
        }
        let kind = generator.number(below: 8)
        let length = kind < 2 ? 0 : kind == 2 ? 1200 + generator.number(below: 191) : generator.number(below: 300)
        let data = bytes(length)
        digest.add(channel.canSendReliable)
        let packet = try? channel.transmit(data, at: time).packet
        add(channel)
        digest.add(packet == nil)
        guard let packet else {
            failures += 1
            clientEnds[client] = clientEnd(client)
            serverEnds[client] = serverEnd(client)
            waiting[client * 2] = []
            waiting[client * 2 + 1] = []
            return
        }
        if isToClient { serverEnds[client] = channel } else { clientEnds[client] = channel }
        digest.add(packet.count)
        digest.add(packet)
        packets += 1
        carry(packet, of: client, isToClient: isToClient)
    }

    /// Loses a packet, repeats it, lets it wait, or delivers all that wait.
    ///
    /// - Parameters:
    ///   - packet: The packet.
    ///   - client: The client that sent it or gets it.
    ///   - isToClient: Whether the client gets it.
    private mutating func carry(_ packet: [UInt8], of client: Int, isToClient: Bool) {
        let place = client * 2 + (isToClient ? 1 : 0)
        let fate = generator.number(below: 10)
        if fate < 2 { return }
        waiting[place].append(packet)
        if fate == 2 && waiting[place].count < Self.held { waiting[place].append(packet) }
        if fate < 5 && waiting[place].count < Self.held { return }
        let isReversed = generator.number(below: 2) != 0
        let arriving = isReversed ? waiting[place].reversed() : waiting[place]
        waiting[place] = []
        for packet in arriving { deliver(packet, of: client, isToClient: isToClient) }
    }

    /// Lets a packet arrive.
    ///
    /// - Parameters:
    ///   - packet: The packet.
    ///   - client: The client that sent it or gets it.
    ///   - isToClient: Whether the client gets it.
    private mutating func deliver(_ packet: [UInt8], of client: Int, isToClient: Bool) {
        var isAccepted = false
        if isToClient {
            if case .payload = clientEnds[client].receive(packet, at: time) { isAccepted = true }
            digest.add(isAccepted)
            add(clientEnds[client])
        } else {
            if generator.number(below: 30) == 0 { ports[client] = UInt16(1024 + generator.number(below: 60_000)) }
            let sender = address(of: client)
            if let index = serverEnds.firstIndex(where: { $0.owns(packet, from: sender) }) {
                serverEnds[index].follow(to: sender)
                if case .payload = serverEnds[index].receive(packet, at: time) { isAccepted = index == client }
            }
            digest.add(isAccepted)
            for channel in serverEnds { add(channel) }
        }
        accepted += isAccepted ? 1 : 0
    }
}
