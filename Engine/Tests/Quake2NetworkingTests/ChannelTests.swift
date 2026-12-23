// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@Suite("Net channel")
struct ChannelTests {
    /// The two ends of a connection between two machines.
    ///
    /// - Returns: The client's channel to the server, and the server's to the client.
    private static func ends() -> (client: NetChannel, server: NetChannel) {
        let server = NetAddress(host: .ipv4(10, 0, 0, 9), port: 27910)
        let client = NetAddress(host: .ipv4(10, 0, 0, 1), port: 27901)
        return (
            NetChannel(as: .client, to: server, clientPort: 1000, at: 0),
            NetChannel(as: .server, to: client, clientPort: 1000, at: 0)
        )
    }

    @Test("T5.3: three clients on a line that loses, repeats and reorders packets, step for step", .tags(.parity))
    func badLine() throws {
        let rows = try Fixture(named: "reference-channel.tsv").rows.filter { $0[0] == "channel" }
        #expect(rows.count == 10)
        for (block, row) in rows.enumerated() {
            var line = BadLine(seed: UInt64(0x5300 + block))
            for _ in 0..<2000 { line.step() }
            let result = [String(line.packets), String(line.accepted), String(line.failures), line.digest.text]
            #expect(result == Array(row[2...]), "block \(block)")
        }
    }

    @Test("T5.3: a packet outside any connection", .tags(.parity))
    func outOfBand() throws {
        let row = try #require(try Fixture(named: "reference-channel.tsv").rows.first { $0[0] == "out of band" })
        let packet = ConnectionlessPacket.packet(with: Array("getchallenge\n".utf8))
        #expect(packet.hexadecimal == row[5])
        #expect(ConnectionlessPacket.payload(of: packet) == Array("getchallenge\n".utf8))
        #expect(ConnectionlessPacket.payload(of: [255, 255, 255]) == nil)
        #expect(ConnectionlessPacket.payload(of: [255, 255, 255, 127, 1]) == nil)
        let long = ConnectionlessPacket.packet(with: [UInt8](repeating: 65, count: 2000))
        #expect(long.count == MessageLimits.packetSize)
    }

    @Test("What is sent reliably comes again until it has arrived")
    func retransmission() throws {
        var (client, server) = Self.ends()
        client.reliable.write("hello")
        // The first packet is lost. The client learns of it from the numbers of the server's answers.
        _ = try client.transmit([], at: 0)
        var payloads: [[UInt8]] = []
        for time in Int32(1)...3 {
            _ = client.receive(try server.transmit([], at: time).packet, at: time)
            #expect(!client.canSendReliable)
            if case .payload(let payload, _) = server.receive(try client.transmit([], at: time).packet, at: time) {
                payloads.append(payload)
            }
        }
        #expect(payloads == [[], [], Array("hello".utf8) + [0]])
        _ = client.receive(try server.transmit([], at: 4).packet, at: 4)
        #expect(client.canSendReliable)
    }

    @Test("T5.6: packets of random bytes are taken or refused, never a crash")
    func randomPackets() {
        var generator = SeededGenerator(seed: 0x5350)
        var (client, server) = Self.ends()
        for time in Int32(0)..<5000 {
            let packet = (0..<generator.number(below: 24)).map { _ in UInt8(truncatingIfNeeded: generator.next()) }
            _ = client.receive(packet, at: time)
            _ = server.owns(packet, from: server.remoteAddress)
            _ = server.receive(packet, at: time)
        }
        #expect(client.incomingSequence > 0)
        #expect(server.incomingSequence > 0)
    }

    @Test("B-5.4: a packet without a whole header is dropped and changes nothing", arguments: 0..<10)
    func short(length: Int) throws {
        var (client, server) = Self.ends()
        let packet = [UInt8](repeating: 0xFE, count: length)
        let before = server
        #expect(server.receive(packet, at: 5) == .tooShort)
        #expect(server == before)
        #expect(!server.owns(packet, from: server.remoteAddress))
        #expect(try server.receive(client.transmit([1], at: 6).packet, at: 6) == .payload([1], dropped: 0))
        if length < 8 { #expect(client.receive(packet, at: 5) == .tooShort) }
    }

    @Test("Another packet of the same number, or an older one, is not taken")
    func stale() throws {
        var (client, server) = Self.ends()
        let first = try client.transmit([1], at: 0).packet
        let second = try client.transmit([2], at: 0).packet
        _ = try client.transmit([3], at: 0)
        let fourth = try client.transmit([4], at: 0).packet
        #expect(server.receive(second, at: 1) == .payload([2], dropped: 1))
        #expect(server.receive(first, at: 1) == .stale(sequence: 1))
        #expect(server.receive(second, at: 1) == .stale(sequence: 2))
        #expect(server.receive(fourth, at: 1) == .payload([4], dropped: 1))
    }

    @Test("What doesn't fit behind the reliable part is left out, and too much reliable data ends the connection")
    func limits() throws {
        var (client, _) = Self.ends()
        client.reliable.write(contentsOf: [UInt8](repeating: 1, count: MessageLimits.reliableSize))
        let full = try client.transmit([1, 2, 3, 4, 5, 6, 7], at: 0)
        #expect(full.packet.count == 1394)
        #expect(full.leftOutUnreliable)
        client.reliable.write(contentsOf: [UInt8](repeating: 1, count: MessageLimits.reliableSize))
        client.reliable.write(UInt8(1))
        #expect(throws: ReliableOverflowError()) { try client.transmit([], at: 0) }
    }

    @Test("A server knows its client by address and number, whatever its port; a client wants the whole address")
    func changedPort() throws {
        var (client, server) = Self.ends()
        let packet = try client.transmit([], at: 0).packet
        let moved = NetAddress(host: .ipv4(10, 0, 0, 1), port: 40_000)
        #expect(server.owns(packet, from: moved))
        #expect(!server.owns(packet, from: NetAddress(host: .ipv4(10, 0, 0, 2), port: 27901)))
        server.follow(to: moved)
        #expect(server.remoteAddress == moved)
        let answer = try server.transmit([], at: 0).packet
        #expect(client.owns(answer, from: client.remoteAddress))
        #expect(!client.owns(answer, from: NetAddress(host: .ipv4(10, 0, 0, 9), port: 1)))
    }

    @Test("The loopback keeps the last four packets each way")
    func loopback() {
        let ends = LoopbackTransport.pair()
        for number in UInt8(1)...6 { ends.client.send([number], to: .loopback) }
        ends.server.send([99], to: .loopback)
        var received: [UInt8] = []
        while let datagram = ends.server.receive() {
            #expect(datagram.sender == .loopback)
            received += datagram.packet
        }
        #expect(received == [3, 4, 5, 6])
        #expect(ends.client.receive() == Datagram(packet: [99], sender: .loopback))
        #expect(ends.client.receive() == nil)
    }

    @Test("Two tasks can use the ends of a loopback at once")
    func loopbackTasks() async {
        let ends = LoopbackTransport.pair()
        await withTaskGroup { group in
            group.addTask { for number in 0..<1000 { ends.client.send([UInt8(number % 256)], to: .loopback) } }
            group.addTask { for _ in 0..<1000 { _ = ends.server.receive() } }
        }
        #expect(ends.client.receive() == nil)
    }
}

@Suite("Addresses")
struct NetAddressTests {
    @Test("An address is written as id's NET_AdrToString writes it")
    func text() {
        #expect(NetAddress.loopback.text == "loopback")
        #expect(NetAddress(host: .ipv4(192, 168, 1, 20), port: 27910).text == "192.168.1.20:27910")
    }
}
