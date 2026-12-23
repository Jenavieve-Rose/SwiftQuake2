// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Collision
import Quake2Foundation
import Quake2Networking

/// A frame with everything that is in it, whether the message brought it or not.
///
/// ```swift
/// if let frame = client.frame { print(frame.entities.count) }
/// ```
struct FrameSnapshot {
    /// The frame's number.
    let number: Int32

    /// The frame that it was described from, or a number that isn't above 0.
    let base: Int32

    /// Whether the client still had that frame.
    let isValid: Bool

    /// How many frames the server left out to save bandwidth.
    let suppressedCount: UInt8

    /// Which areas can be seen.
    let areas: [UInt8]

    /// The player.
    let player: PlayerState

    /// The entities by number.
    let entities: [EntityState]
}

/// As much of a client as it takes to put frames together (`CL_ParseFrame`).
///
/// ```swift
/// var client = DemoClient()
/// let messages = try client.receive(packet)
/// ```
struct DemoClient {
    /// How many old frames are kept (`UPDATE_BACKUP`).
    private static let keptFrames = 16

    /// Returns where a frame is kept (`UPDATE_MASK`).
    ///
    /// - Parameter number: The frame's number, which can be anything in a damaged message.
    /// - Returns: The place in the list.
    private static func place(of number: Int32) -> Int {
        Int(number) & (keptFrames - 1)
    }

    /// What takes messages apart.
    private var decoder = ServerMessageDecoder(accepting: .recorded)

    /// The last frames, each at its number modulo 16.
    private var frames = [FrameSnapshot?](repeating: nil, count: keptFrames)

    /// What entities are like when they come into view.
    private(set) var baselines = EntityBaselines()

    /// What the server said about itself.
    private(set) var data: ServerData?

    /// How many can play, as the server says.
    private(set) var playerLimit = 1

    /// The last frame.
    private(set) var frame: FrameSnapshot?

    /// Takes a packet.
    ///
    /// - Parameter packet: The packet without its header.
    /// - Returns: The messages in it.
    /// - Throws: `MalformedDataError` if something in it isn't allowed.
    mutating func receive(_ packet: [UInt8]) throws(MalformedDataError) -> [ServerMessage] {
        let messages = try decoder.decode(packet)
        for message in messages {
            switch message {
            case .serverData(let new):
                self = DemoClient(continuing: decoder)
                data = new
            case .baseline(let delta): baselines[delta.number] = delta.applied(to: EntityState(number: delta.number))
            case .configString(.playerLimit, let text): playerLimit = Int(text) ?? 1
            case .frame(let new): try take(new)
            default: break
            }
        }
        return messages
    }

    /// Creates a client that has seen nothing.
    init() {}

    /// Creates a client that forgets everything but the server's protocol, as for a new map.
    ///
    /// - Parameter decoder: What takes messages apart.
    private init(continuing decoder: ServerMessageDecoder) {
        self.decoder = decoder
    }

    /// Puts a frame together.
    ///
    /// - Parameter message: What the server sent of it.
    /// - Throws: `MalformedDataError` if it says something about an entity that isn't there.
    private mutating func take(_ message: FrameMessage) throws(MalformedDataError) {
        let old = message.base > 0 ? frames[Self.place(of: message.base)] : nil
        var player = message.player.applied(to: old?.player ?? PlayerState())
        if data?.isRecorded == true { player.movement.kind = .frozen }
        let new = FrameSnapshot(
            number: message.number, base: message.base, isValid: message.base <= 0 || old?.number == message.base,
            suppressedCount: message.suppressedCount, areas: message.areas, player: player,
            entities: try EntityChange.apply(message.entities, to: old?.entities ?? [], baselines: baselines))
        frames[Self.place(of: message.number)] = new
        frame = new
    }
}
