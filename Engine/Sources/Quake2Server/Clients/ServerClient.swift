// SPDX-License-Identifier: GPL-2.0-or-later
// client_t and client_frame_t of id's server/server.h.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// One of the server's places for players, with its connection.
///
/// The server has as many as `maxclients` says. The player in place 0 has entity 1.
///
/// ```swift
/// for client in clients where client.phase == .spawned { … }
/// ```
struct ServerClient: Sendable {
    /// How far a player's connection is (`client_state_t`).
    enum Phase: Int, Sendable {
        /// The place is free.
        case free

        /// The player has left, but the last message may still have to be sent again.
        case zombie

        /// The player has a place, but isn't in the map yet.
        case connected

        /// The player is in the map.
        case spawned

        /// Whether someone plays or is about to.
        var isJoined: Bool { self == .connected || self == .spawned }
    }

    /// How many milliseconds a player may move in sixteen frames: their length, and some more.
    static let commandTimeAllowance: Int32 = 1800

    /// How many answer times are averaged (`LATENCY_COUNTS`).
    static let latencyCount = 16

    /// How many frames of messages count for the rate: one second (`RATE_MESSAGES`).
    static let rateMessageCount = 10

    /// How far the connection is.
    var phase = Phase.free

    /// Whether the game has a body for the player in this map.
    ///
    /// A player who reconnects keeps it.
    var hasBody = false

    /// The player's entity.
    let entity: EntityNumber

    /// The settings that the player's machine sent, after the game looked at them.
    var userInfo = InfoString()

    /// The number of the last frame that the client has, or 0 and less for none.
    var lastFrame: Int32 = 0

    /// The last movement command, which stands in for lost ones.
    var lastCommand = UserCommand()

    /// How many milliseconds the player may still move before the next allowance.
    ///
    /// id's server gave a new player nothing until then (bug B-6.13).
    var commandTime = commandTimeAllowance

    /// The last answer times in milliseconds.
    var latencies = [Int32](repeating: 0, count: latencyCount)

    /// The average answer time in milliseconds.
    var ping: Int32 = 0

    /// How many bytes were sent in each of the last ten frames.
    var messageSizes = [Int](repeating: 0, count: rateMessageCount)

    /// How many bytes a second the player wants at most.
    var rate = 5000

    /// How many frames were left out for the rate since the last one that was sent.
    var suppressedCount = 0

    /// The player's name with the top bit of each letter cleared.
    var name = ""

    /// The level that a printed text needs to be sent.
    var messageLevel: Int32 = 0

    /// What is sent with the next frame and may be lost.
    var datagram = MessageWriter()

    /// The last sixteen frames, by the low bits of their numbers.
    var frames = [ClientFrame](repeating: ClientFrame(), count: ClientFrame.backupCount)

    /// The server's time at the last packet.
    var lastMessageTime: Int32 = 0

    /// The server's time when the player joined.
    var connectTime: Int32 = 0

    /// The connection.
    var channel: NetChannel

    /// Creates a free place.
    ///
    /// - Parameter entity: The entity of the player who will have it.
    init(entity: EntityNumber) {
        self.entity = entity
        channel = NetChannel(as: .server, to: .loopback, clientPort: 0, at: 0)
    }

    /// Adds a message to what is sent.
    ///
    /// - Parameters:
    ///   - bytes: The message.
    ///   - isReliable: `true` if it must arrive.
    mutating func write(_ bytes: [UInt8], isReliable: Bool) {
        if isReliable { channel.reliable.write(contentsOf: bytes) } else { datagram.write(contentsOf: bytes) }
    }

    /// Prints a text for the player, if the player wants such texts (`SV_ClientPrintf`).
    ///
    /// - Parameters:
    ///   - text: The text, of which 1,023 characters are sent at most (bug B-6.2).
    ///   - level: How much it matters.
    mutating func print(_ text: String, level: PrintLevel) {
        guard Int32(level.rawValue) >= messageLevel else { return }
        channel.reliable.write(.print(level, text.cut(to: 1023)))
    }
}

/// What a player was sent in one frame, from which later frames are described (`client_frame_t`).
///
/// ```swift
/// client.frames[Int(number) & ClientFrame.mask] = frame
/// ```
struct ClientFrame: Sendable, Hashable {
    /// How many frames are kept (`UPDATE_BACKUP`).
    static let backupCount = 16

    /// The bits of a frame's number that give its place among those kept.
    static let mask = backupCount - 1

    /// The areas that the player can see into, one bit for each.
    var areas: [UInt8] = []

    /// The player.
    var player = PlayerState()

    /// The entities in view, by number.
    var entities: [EntityState] = []

    /// The server's time when the frame was made.
    var sentTime: Int32 = 0
}

extension String {
    /// Returns the start of the text.
    ///
    /// - Parameter count: The most characters to keep.
    /// - Returns: The text, cut if it is longer.
    func cut(to count: Int) -> String {
        unicodeScalars.count <= count ? self : String(String.UnicodeScalarView(unicodeScalars.prefix(count)))
    }
}
