// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// A client that does only what a test tells it, and keeps what it hears.
///
/// ```swift
/// client.type("say hello")
/// try await room.step(&client)
/// #expect(client.prints == ["…"])
/// ```
struct TestClient {
    /// The client's address.
    var address: NetAddress

    /// The client's number for itself.
    private let port: UInt16

    /// What the server has said outside the connection.
    private(set) var asides: [String] = []

    /// The messages of the connection.
    private(set) var messages: [ServerMessage] = []

    /// The connection, or `nil` before the server has let the client in.
    private(set) var channel: NetChannel?

    /// The packets that wait to be sent.
    private var packets: [[UInt8]] = []

    /// What reads the server's messages.
    private var decoder = ServerMessageDecoder(accepting: .live)

    /// Creates a client.
    ///
    /// - Parameter number: Its number, from 1, which is the end of its address.
    init(_ number: UInt8) {
        address = NetAddress(host: .ipv4(10, 0, 0, number), port: 27901)
        port = UInt16(number)
    }

    /// The printed texts.
    var prints: [String] {
        messages.compactMap { if case .print(_, let text) = $0 { text } else { nil } }
    }

    /// The frames.
    var frames: [FrameMessage] {
        messages.compactMap { if case .frame(let frame) = $0 { frame } else { nil } }
    }

    /// The sounds.
    var sounds: [SoundMessage] {
        messages.compactMap { if case .sound(let sound) = $0 { sound } else { nil } }
    }

    /// Forgets what the client has heard.
    mutating func forget() {
        asides = []
        messages = []
    }

    /// Says something outside the connection.
    ///
    /// - Parameter text: What to say.
    mutating func say(_ text: String) {
        packets.append(ConnectionlessPacket.packet(with: text.latin1Bytes))
    }

    /// Asks to join, with the last challenge.
    ///
    /// - Parameter settings: The settings behind the name.
    mutating func askToJoin(settings: String = "") {
        let number = asides.last { $0.hasPrefix("challenge ") }?.dropFirst(10) ?? "0"
        say("connect 34 \(port) \(number) \"\\name\\Player\(port)\(settings)\"\n")
    }

    /// Types a command.
    ///
    /// - Parameter text: The command.
    mutating func type(_ text: String) {
        send(.command(text))
    }

    /// Sends a message that must arrive.
    ///
    /// - Parameter message: The message.
    mutating func send(_ message: ClientMessage) {
        channel?.reliable.write(message, sequence: 0)
        transmit([])
    }

    /// Moves.
    ///
    /// - Parameter milliseconds: How long the movement takes.
    mutating func move(for milliseconds: UInt8) {
        var command = UserCommand()
        command.milliseconds = milliseconds
        move(by: command, lastFrame: -1)
    }

    /// Moves in any way.
    ///
    /// - Parameters:
    ///   - command: The movement.
    ///   - lastFrame: The last frame that the client says it has.
    mutating func move(by command: UserCommand, lastFrame: Int32) {
        guard let channel else { return }
        var writer = MessageWriter()
        let move = MoveMessage(lastFrame: lastFrame, commands: [UserCommand(), UserCommand(), command])
        writer.write(.move(move), sequence: channel.outgoingSequence)
        transmit(writer.bytes)
    }

    /// Sends a packet without news, which says what has arrived.
    mutating func stayInTouch() {
        transmit([])
    }

    /// Makes a packet.
    ///
    /// - Parameter unreliable: What may be lost.
    mutating func transmit(_ unreliable: [UInt8]) {
        if let transmission = try? channel?.transmit(unreliable, at: 0) { packets.append(transmission.packet) }
    }

    /// Returns the packets that wait, and forgets them.
    ///
    /// - Returns: The packets.
    mutating func takePackets() -> [[UInt8]] {
        defer { packets = [] }
        return packets
    }

    /// Takes a packet of the server.
    ///
    /// - Parameter packet: The packet.
    /// - Throws: An error if the server's message is damaged.
    mutating func hear(_ packet: [UInt8]) throws {
        if let payload = ConnectionlessPacket.payload(of: packet) {
            let text = String(latin1: payload)
            asides.append(text)
            if text == "client_connect" {
                channel = NetChannel(as: .client, to: .loopback, clientPort: port, at: 0)
            }
        } else if case .payload(let payload, _) = channel?.receive(packet, at: 0) {
            messages += try decoder.decode(Array(payload))
        }
    }
}
