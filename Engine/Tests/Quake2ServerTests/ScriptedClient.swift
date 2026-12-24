// SPDX-License-Identifier: GPL-2.0-or-later
// A player of the reference's program refplay.
import Foundation
import Quake2Collision
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport

/// How bad the line and the players of a run are.
struct ScriptedConditions: Sendable {
    /// How many packets of a hundred get lost.
    var loss = 0

    /// Whether players fall silent, leave and join again.
    var isWild = false

    /// How long a step lasts, in milliseconds.
    static let step: UInt8 = 50
}

/// A client that joins, answers the sign-on, moves and types, all by seeded numbers.
///
/// ```swift
/// client.step(&line)
/// transport.deliver(…)
/// ```
struct ScriptedClient {
    /// A packet of the server on its way to the client.
    struct Arrival {
        /// The packet.
        let packet: [UInt8]

        /// The server's frame when it was sent.
        let frame: Int32
    }

    /// The client's number, from 0.
    let number: Int

    /// The client's address.
    let address: NetAddress

    /// Whether the server has said that the client may join.
    private var isConnected = false

    /// Whether the client has asked to enter the map.
    private var hasEntered = false

    /// The last frame that the client says it has.
    private var lastFrame: Int32 = 0

    /// How many steps the client stays silent.
    private var silence = 0

    /// How many steps ago the last packet came.
    private var unheard = 0

    /// The connection.
    private var channel: NetChannel

    /// The last three movements.
    private var commands = [UserCommand](repeating: UserCommand(), count: 3)

    /// What a player of id's own game goes on doing.
    private(set) var habit = PlayerHabit()

    /// The packets that have come.
    var inbox: [Arrival] = []

    /// The packets that come a step late.
    private var late: [[UInt8]] = []

    /// Creates a client that hasn't joined.
    ///
    /// - Parameters:
    ///   - number: The client's number, from 0.
    ///   - isLocal: `true` if it runs on the server's own Mac.
    init(number: Int, isLocal: Bool) {
        self.number = number
        address = isLocal ? .loopback : NetAddress(host: .ipv4(10, 0, 0, UInt8(1 + number)), port: 27901)
        channel = NetChannel(as: .client, to: .loopback, clientPort: UInt16(1000 + number), at: 0)
    }

    /// Lets the client do a step.
    ///
    /// - Parameter line: The line that it speaks on.
    mutating func step(_ line: inout ScriptedLine) {
        for packet in late { line.transport.deliver(packet, from: address) }
        late = []
        unheard += 1
        if unheard > 60 { isConnected = false }
        for arrival in inbox { hear(arrival, &line) }
        inbox = []
        guard isConnected else {
            if line.generator.number(below: 8) == 0 { sayAside("getchallenge\n", &line) }
            return
        }
        guard silence == 0 else {
            silence -= 1
            return
        }
        doSomething(&line)
        let move = hasEntered ? nextMove(&line) : []
        if let transmission = try? channel.transmit(move, at: 0) { send(transmission.packet, &line) }
    }

    // MARK: Speaking

    /// Puts a packet on the line, which can lose, delay or repeat it.
    ///
    /// - Parameters:
    ///   - packet: The packet.
    ///   - line: The line.
    private mutating func send(_ packet: [UInt8], _ line: inout ScriptedLine) {
        let loss = line.conditions.loss
        if line.generator.number(below: 100) < loss { return }
        if loss > 0, line.generator.number(below: 40) == 0 {
            late.append(packet)
            return
        }
        line.transport.deliver(packet, from: address)
        if loss > 0, line.generator.number(below: 50) == 0 { line.transport.deliver(packet, from: address) }
    }

    /// Says something outside the connection.
    ///
    /// - Parameters:
    ///   - text: What to say.
    ///   - line: The line.
    private mutating func sayAside(_ text: String, _ line: inout ScriptedLine) {
        send(ConnectionlessPacket.packet(with: Array(text.utf8)), &line)
    }

    /// Types a command.
    ///
    /// - Parameter text: The command.
    private mutating func type(_ text: String) {
        channel.reliable.write(.command(text), sequence: 0)
    }

    /// Returns random settings.
    ///
    /// - Parameter line: The line, whose numbers are used.
    /// - Returns: The settings as an info string.
    private func settings(_ line: inout ScriptedLine) -> String {
        if let script = line.script { return script.settings(of: number, using: &line.generator) }
        let version = line.generator.number(below: 10)
        var skin = line.generator.number(below: line.conditions.isWild ? 4 : 2)
        let rate = 500 + line.generator.number(below: 15000)
        let level = line.generator.number(below: 4)
        let fieldOfView = line.generator.number(below: 200)
        if isConnected { skin &= 1 }
        let skins = ["male/grunt", "female/athena", "male/banned", "male/unwanted"]
        return "\\name\\player\(number)_\(version)\\skin\\\(skins[skin])\\rate\\\(rate)\\msg\\\(level)"
            + "\\fov\\\(fieldOfView)"
    }

    /// Does something besides moving, now and then.
    ///
    /// - Parameter line: The line.
    private mutating func doSomething(_ line: inout ScriptedLine) {
        if let script = line.script {
            if hasEntered, let text = script.command(of: number, using: &line.generator) { type(text) }
            if line.generator.number(below: 300) == 0 {
                channel.reliable.write(.userInfo(settings(&line)), sequence: 0)
            }
            return
        }
        let isWild = line.conditions.isWild
        switch line.generator.number(below: 400) {
        case 0 where isWild: silence = line.generator.number(below: 80)
        case 1 where isWild: type("disconnect")
        case 2: sayAside("status\n", &line)
        case 3: sayAside("info \(line.generator.number(below: 2) != 0 ? 34 : 33)\n", &line)
        case 4: sayAside("ping", &line)
        case 5 where isWild: sayAside("getchallenge\n", &line)
        case ..<20:
            let typed = ["use blaster", "say hello there", "inven", "wave 1", "info", "score \"a b\" c"]
            type(typed[line.generator.number(below: 6)])
        case ..<24: channel.reliable.write(.userInfo(settings(&line)), sequence: 0)
        default: break
        }
    }

    /// Returns the message of the next movement.
    ///
    /// - Parameter line: The line.
    /// - Returns: The message. One of a hundred of the scripted game has a wrong checksum.
    private mutating func nextMove(_ line: inout ScriptedLine) -> [UInt8] {
        var last = lastFrame
        let next: UserCommand
        if let script = line.script {
            next = script.move(of: number, habit: &habit, using: &line.generator)
        } else {
            next = Self.wildMove(using: &line.generator)
        }
        commands = [commands[1], commands[2], next]
        if line.script == nil {
            let choice = line.generator.number(below: 50)
            if choice == 0 { last = -1 } else if choice < 4 { last -= Int32(line.generator.number(below: 15)) }
        }
        var writer = MessageWriter()
        writer.write(.move(MoveMessage(lastFrame: last, commands: commands)), sequence: channel.outgoingSequence)
        var bytes = writer.bytes
        if line.script == nil, line.generator.number(below: 100) == 0 { bytes[1] ^= 1 }
        return bytes
    }

    /// Returns a random movement of the scripted game's players.
    ///
    /// - Parameter generator: The source of its numbers.
    /// - Returns: The movement.
    private static func wildMove(using generator: inout SeededGenerator) -> UserCommand {
        var next = UserCommand()
        next.milliseconds = generator.number(below: 20) != 0 ? ScriptedConditions.step : 200
        next.buttons = generator.number(below: 6) == 0 ? 1 : 0
        next.angles.x = Int16(generator.number(below: 16384) - 8192)
        next.angles.y = Int16(generator.number(below: 65536) - 32768)
        next.forward = Int16(generator.number(below: 3) * 200 - 200)
        next.side = Int16(generator.number(below: 3) * 200 - 200)
        if generator.number(below: 5) == 0 {
            next.up = 200
        } else if generator.number(below: 9) == 0 {
            next.up = -200
        }
        next.impulse = UInt8(generator.number(below: 8))
        next.lightLevel = UInt8(generator.number(below: 256))
        return next
    }

    // MARK: Hearing

    /// Returns the rest of the line behind a text in a packet.
    ///
    /// - Parameters:
    ///   - text: The text.
    ///   - bytes: The packet.
    /// - Returns: What follows up to the end of the line, or `nil` if the text isn't there.
    private static func line(after text: String, in bytes: Data) -> String? {
        guard let range = bytes.range(of: Data(text.utf8)) else { return nil }
        return String(latin1: bytes[range.upperBound...].prefix(255).prefix { $0 != 0 && $0 != 10 })
    }

    /// Takes a packet of the server.
    ///
    /// - Parameters:
    ///   - arrival: The packet.
    ///   - line: The line, for an answer.
    private mutating func hear(_ arrival: Arrival, _ line: inout ScriptedLine) {
        unheard = 0
        if let payload = ConnectionlessPacket.payload(of: arrival.packet) {
            hearAside(Data(payload), &line)
            return
        }
        guard isConnected, case .payload(let payload, _) = channel.receive(arrival.packet, at: 0) else { return }
        let data = Data(payload)
        if hasEntered { lastFrame = arrival.frame }
        if let rest = Self.line(after: "cmd configstrings ", in: data) {
            type("configstrings \(rest)")
        } else if let rest = Self.line(after: "cmd baselines ", in: data) {
            type("baselines \(rest)")
        } else if let rest = Self.line(after: "precache ", in: data) {
            type("begin \(rest)")
            hasEntered = true
            lastFrame = -1
        } else if Self.line(after: "reconnect", in: data) != nil {
            type("new")
            hasEntered = false
        }
    }

    /// Takes something that the server said outside the connection.
    ///
    /// - Parameters:
    ///   - data: What it said.
    ///   - line: The line, for an answer.
    private mutating func hearAside(_ data: Data, _ line: inout ScriptedLine) {
        if let rest = Self.line(after: "challenge ", in: data) {
            let settings = settings(&line)
            sayAside("connect 34 \(1000 + number) \(Int32(cText: rest)) \"\(settings)\"\n", &line)
        } else if Self.line(after: "client_connect", in: data) != nil, !isConnected {
            channel = NetChannel(as: .client, to: .loopback, clientPort: UInt16(1000 + number), at: 0)
            isConnected = true
            hasEntered = false
            lastFrame = -1
            commands = Array(repeating: UserCommand(), count: 3)
            type("new")
        }
    }
}

/// What the scripted clients speak on.
struct ScriptedLine {
    /// The server's end.
    let transport: ScriptedTransport

    /// How bad it is.
    let conditions: ScriptedConditions

    /// The source of every chance.
    var generator: SeededGenerator

    /// What the players do in id's own game, or `nil` for the scripted one.
    var script: PlayerScript?
}
