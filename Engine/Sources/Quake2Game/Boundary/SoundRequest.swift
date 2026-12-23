// SPDX-License-Identifier: GPL-2.0-or-later
// The arguments of SV_StartSound, and CHAN_ and ATTN_ of id's game/q_shared.h.
public import Quake2Networking

/// A sound that an entity is to make.
///
/// Its numbers are meant to be from 0 to 1 for the volume, 0 to 4 for the fade and 0 to 0.255 seconds for the delay.
/// The server brings others into range, with a message on the console (bug B-6.9).
///
/// ```swift
/// engine.play(SoundRequest(shot, of: player, on: .weapon))
/// engine.play(SoundRequest(alarm, of: speaker, on: [.voice, .toEveryone], attenuation: 0))
/// ```
public struct SoundRequest: Sendable, Hashable {
    /// The sound.
    public var sound: SoundIndex

    /// The entity that makes it.
    public var entity: EntityNumber

    /// Which of the entity's sounds it replaces, and how it is sent.
    public var channel: SoundChannel

    /// How loud it is, from 0 to 1.
    public var volume: Float

    /// How fast it fades with the distance, from 0, heard everywhere, to 4.
    public var attenuation: Float

    /// How many seconds into the frame it starts.
    public var delay: Float

    /// Where it comes from, or `nil` for the entity's own place.
    public var origin: SIMD3<Float>?

    /// Creates a request.
    ///
    /// - Parameters:
    ///   - sound: The sound.
    ///   - entity: The entity that makes it.
    ///   - channel: Which of the entity's sounds it replaces, and how it is sent.
    ///   - volume: How loud it is, from 0 to 1.
    ///   - attenuation: How fast it fades with the distance, from 0 to 4 (`ATTN_NORM` is 1).
    ///   - delay: How many seconds into the frame it starts.
    ///   - origin: Where it comes from, or `nil` for the entity's own place.
    public init(
        _ sound: SoundIndex, of entity: EntityNumber, on channel: SoundChannel = .automatic, volume: Float = 1,
        attenuation: Float = 1, delay: Float = 0, at origin: SIMD3<Float>? = nil
    ) {
        self.sound = sound
        self.entity = entity
        self.channel = channel
        self.volume = volume
        self.attenuation = attenuation
        self.delay = delay
        self.origin = origin
    }
}

/// Which of an entity's sounds a new one replaces, and how it is sent (`CHAN_`).
///
/// The first three bits are the number of the channel. The other two say how the sound is sent.
///
/// ```swift
/// let channel: SoundChannel = [.voice, .toEveryone]
/// ```
public struct SoundChannel: OptionSet, Sendable, Hashable {
    /// The channel and its bits as id's number.
    public let rawValue: Int32

    /// Creates a channel from id's number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// A channel that is free (`CHAN_AUTO`).
    public static let automatic: SoundChannel = []

    /// The channel of the weapon (`CHAN_WEAPON`).
    public static let weapon = SoundChannel(rawValue: 1)

    /// The channel of the voice (`CHAN_VOICE`).
    public static let voice = SoundChannel(rawValue: 2)

    /// The channel of things picked up (`CHAN_ITEM`).
    public static let item = SoundChannel(rawValue: 3)

    /// The channel of the body (`CHAN_BODY`).
    public static let body = SoundChannel(rawValue: 4)

    /// All players get the sound, not only those within hearing (`CHAN_NO_PHS_ADD`).
    public static let toEveryone = SoundChannel(rawValue: 8)

    /// The sound must arrive (`CHAN_RELIABLE`).
    public static let reliable = SoundChannel(rawValue: 16)
}
