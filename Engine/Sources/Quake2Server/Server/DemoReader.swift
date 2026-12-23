// SPDX-License-Identifier: GPL-2.0-or-later
// SV_BeginDemoserver of id's server/sv_user.c, and the demo half of SV_SendClientMessages in sv_send.c.
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2Networking

/// A recorded game, read one message at a time.
///
/// ```swift
/// var demo = DemoReader(bytes)
/// while case .message(let message) = demo.next() { send(message) }
/// ```
struct DemoReader: Sendable {
    /// What comes next.
    enum Item: Sendable, Hashable {
        /// A message for the client.
        case message([UInt8])

        /// The demo is over.
        case end

        /// The length of the next message can't be right.
        case damaged(length: Int32)
    }

    /// The whole file.
    private let bytes: [UInt8]

    /// Where the next message begins.
    private var position = 0

    /// Opens a demo.
    ///
    /// - Parameter bytes: The file.
    init(_ bytes: [UInt8]) {
        self.bytes = bytes
    }

    /// Reads the next message.
    ///
    /// - Returns: The message, or why there is none.
    mutating func next() -> Item {
        guard position + 4 <= bytes.count else { return .end }
        var length: UInt32 = 0
        for index in 0..<4 { length |= UInt32(bytes[position + index]) << (8 * index) }
        let count = Int32(bitPattern: length)
        if count == -1 { return .end }
        guard 0...Int32(MessageLimits.packetSize) ~= count else { return .damaged(length: count) }
        let start = position + 4
        guard start + Int(count) <= bytes.count, count > 0 else { return .end }
        position = start + Int(count)
        return .message(Array(bytes[start..<position]))
    }
}

extension GameServer {
    /// Opens the demo that the level is named after (`SV_BeginDemoserver`).
    ///
    /// - Throws: `EngineError.drop` if there is none.
    func openDemo() throws(EngineError) {
        let name = "demos/\(levelName)"
        guard let file = files.file(named: name) else { throw .drop("Couldn't open \(name)\n") }
        demo = DemoReader(try file.contents())
    }

    /// Returns the next message of the demo that is shown.
    ///
    /// - Returns: The message, which is empty if no demo runs or the game is paused, or `nil` if the demo has just
    ///   ended and nothing is to be sent.
    /// - Throws: `EngineError.drop` if a message is longer than a packet.
    func nextDemoMessage() throws(EngineError) -> [UInt8]? {
        guard engine.phase == .demo, demo != nil, !engine.variables[ServerVariables.isPaused] else { return [] }
        switch demo?.next() {
        case .message(let message): return message
        case .damaged(let length) where length > 0:
            throw .drop("SV_SendClientMessages: msglen > MAX_MSGLEN")
        case .damaged(let length):
            // id's server read such a message over its own memory (bug B-6.16).
            engine.log("The demo has a message of \(length) bytes and ends here.\n")
        case .end, nil: break
        }
        demo = nil
        goToNextLevel()
        return nil
    }
}
