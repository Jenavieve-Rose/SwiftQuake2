// SPDX-License-Identifier: GPL-2.0-or-later
// CL_ParseStartSoundPacket of id's client/cl_parse.c, and SV_StartSound of server/sv_send.c.
import Quake2Foundation

/// A sound that begins (`svc_sound`).
///
/// What a message leaves out has its usual value: full volume, normal attenuation and no delay.
///
/// ```swift
/// let sound = SoundMessage(sound: index, source: SoundMessage.Source(entity: player, channel: 2))
/// ```
public struct SoundMessage: Sendable, Hashable {
    /// What makes the sound.
    public struct Source: Sendable, Hashable {
        /// The entity, whose movement the sound follows.
        public let entity: EntityNumber

        /// Which of the entity's eight channels it takes.
        ///
        /// A new sound ends the one before it on every channel but 0.
        public let channel: UInt8

        /// The bits of the channel.
        private static let channelMask: UInt8 = 7

        /// How far the entity's number is moved to the left.
        private static let entityShift = 3

        /// Creates a source.
        ///
        /// - Parameters:
        ///   - entity: The entity.
        ///   - channel: The channel, of which only the lowest three bits count.
        public init(entity: EntityNumber, channel: UInt8) {
            self.entity = entity
            self.channel = channel & Self.channelMask
        }

        /// Reads a source.
        ///
        /// id's client took entity 1,024 for one that exists, and used what was behind its table (bug B-5.4).
        ///
        /// - Parameter message: The message.
        /// - Throws: `MalformedDataError` if there is no such entity, or the message ends first.
        init(from message: inout MessageReader) throws(MalformedDataError) {
            let packed = Int(try message.readInteger(as: Int16.self))
            guard let entity = EntityNumber(packed >> Self.entityShift) else {
                throw message.malformed("there is no entity \(packed >> Self.entityShift)")
            }
            self.init(entity: entity, channel: UInt8(truncatingIfNeeded: packed))
        }

        /// The source as it is sent.
        var packed: Int16 {
            Int16(truncatingIfNeeded: entity.index << Self.entityShift | Int(channel))
        }
    }

    /// Which of the values that can be left out a message has (`SND_`).
    private struct Fields: OptionSet {
        /// The set as id's bits.
        let rawValue: UInt8

        /// The volume (`SND_VOLUME`).
        static let volume = Fields(rawValue: 1)

        /// The attenuation (`SND_ATTENUATION`).
        static let attenuation = Fields(rawValue: 2)

        /// The place (`SND_POS`).
        static let position = Fields(rawValue: 4)

        /// The entity and the channel (`SND_ENT`).
        static let source = Fields(rawValue: 8)

        /// The delay (`SND_OFFSET`).
        static let delay = Fields(rawValue: 16)
    }

    /// The sound.
    public let sound: SoundIndex

    /// How loud it is, from 0 to 1, if that isn't 1.
    public let volume: Float?

    /// How fast it gets quieter with the distance, from 0 for everywhere up to 3.98, if that isn't 1.
    public let attenuation: Float?

    /// After how many milliseconds it begins, if that isn't at once.
    ///
    /// These are whole milliseconds, because id's fractions of a second don't come out of a message as they went in.
    public let delay: UInt8?

    /// What makes the sound, if anything does.
    public let source: Source?

    /// Where it is, if that isn't where the entity is.
    public let position: SIMD3<Float>?

    /// How many steps of the attenuation make 1.
    private static let attenuationSteps: Float = 64

    /// Creates a sound.
    ///
    /// - Parameters:
    ///   - sound: The sound.
    ///   - volume: How loud it is, or `nil` for 1.
    ///   - attenuation: How fast it gets quieter with the distance, or `nil` for 1.
    ///   - delay: After how many milliseconds it begins, or `nil` for at once.
    ///   - source: What makes it.
    ///   - position: Where it is, or `nil` for where the entity is.
    public init(
        sound: SoundIndex, volume: Float? = nil, attenuation: Float? = nil, delay: UInt8? = nil,
        source: Source? = nil, position: SIMD3<Float>? = nil
    ) {
        self.sound = sound
        self.volume = volume
        self.attenuation = attenuation
        self.delay = delay
        self.source = source
        self.position = position
    }

    /// Reads a sound behind its first byte.
    ///
    /// - Parameter message: The message.
    /// - Throws: `MalformedDataError` if there is no such entity, or the message ends first.
    init(from message: inout MessageReader) throws(MalformedDataError) {
        let fields = Fields(rawValue: try message.readInteger(as: UInt8.self))
        sound = SoundIndex(rawValue: try message.readInteger(as: UInt8.self))
        volume = fields.contains(.volume) ? try WireFormat.share.read(&message) : nil
        attenuation =
            fields.contains(.attenuation)
            ? Float(try message.readInteger(as: UInt8.self)) / Self.attenuationSteps : nil
        delay = fields.contains(.delay) ? try message.readInteger(as: UInt8.self) : nil
        source = fields.contains(.source) ? try Source(from: &message) : nil
        position = fields.contains(.position) ? try message.readPosition() : nil
    }

    /// Writes the sound behind its first byte.
    ///
    /// - Parameter message: The message.
    func write(to message: inout MessageWriter) {
        var fields: Fields = []
        if volume != nil { fields.insert(.volume) }
        if attenuation != nil { fields.insert(.attenuation) }
        if position != nil { fields.insert(.position) }
        if source != nil { fields.insert(.source) }
        if delay != nil { fields.insert(.delay) }
        message.write(fields.rawValue)
        message.write(sound.rawValue)
        if let volume { WireFormat.share.write(volume, &message) }
        if let attenuation { WireFormat.whole.write(attenuation * Self.attenuationSteps, &message) }
        if let delay { message.write(delay) }
        if let source { message.write(source.packed) }
        if let position { message.writePosition(position) }
    }
}
