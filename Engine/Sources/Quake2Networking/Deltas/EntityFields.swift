// SPDX-License-Identifier: GPL-2.0-or-later
// The U_ bits of id's qcommon/qcommon.h, and the order in which MSG_WriteDeltaEntity sends what they announce.

/// Which values of an entity a message brings (`U_`).
///
/// ``EntityDelta`` finds them; nobody else has to.
///
/// ```swift
/// delta.fields.contains(.originX)
/// ```
public struct EntityFields: OptionSet, Sendable, Hashable {
    /// The set as id's bits.
    public let rawValue: UInt32

    /// Creates a set from id's bits.
    ///
    /// - Parameter rawValue: The bits. Those without a name announce nothing.
    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    /// The first coordinate of the place (`U_ORIGIN1`).
    public static let originX = EntityFields(rawValue: 1 << 0)

    /// The second coordinate (`U_ORIGIN2`).
    public static let originY = EntityFields(rawValue: 1 << 1)

    /// The yaw (`U_ANGLE2`).
    public static let yaw = EntityFields(rawValue: 1 << 2)

    /// The roll (`U_ANGLE3`).
    public static let roll = EntityFields(rawValue: 1 << 3)

    /// The frame in one byte (`U_FRAME8`).
    public static let narrowFrame = EntityFields(rawValue: 1 << 4)

    /// What happens in this frame only (`U_EVENT`).
    public static let event = EntityFields(rawValue: 1 << 5)

    /// Nothing: the entity is gone (`U_REMOVE`).
    public static let isRemoved = EntityFields(rawValue: 1 << 6)

    /// There is a second byte of bits (`U_MOREBITS1`).
    static let hasSecondByte = EntityFields(rawValue: 1 << 7)

    /// The entity's number takes two bytes (`U_NUMBER16`).
    static let wideNumber = EntityFields(rawValue: 1 << 8)

    /// The third coordinate (`U_ORIGIN3`).
    public static let originZ = EntityFields(rawValue: 1 << 9)

    /// The pitch (`U_ANGLE1`).
    public static let pitch = EntityFields(rawValue: 1 << 10)

    /// The model (`U_MODEL`).
    public static let model = EntityFields(rawValue: 1 << 11)

    /// How it is drawn, in one byte; with ``wideRenderFlags``, in four (`U_RENDERFX8`).
    public static let narrowRenderFlags = EntityFields(rawValue: 1 << 12)

    /// The effects in one byte; with ``wideEffects``, in four (`U_EFFECTS8`).
    public static let narrowEffects = EntityFields(rawValue: 1 << 14)

    /// There is a third byte of bits (`U_MOREBITS2`).
    static let hasThirdByte = EntityFields(rawValue: 1 << 15)

    /// The skin in one byte; with ``wideSkin``, in four (`U_SKIN8`).
    public static let narrowSkin = EntityFields(rawValue: 1 << 16)

    /// The frame in two bytes (`U_FRAME16`).
    public static let wideFrame = EntityFields(rawValue: 1 << 17)

    /// How it is drawn, in two bytes (`U_RENDERFX16`).
    public static let wideRenderFlags = EntityFields(rawValue: 1 << 18)

    /// The effects in two bytes (`U_EFFECTS16`).
    public static let wideEffects = EntityFields(rawValue: 1 << 19)

    /// The second model (`U_MODEL2`).
    public static let model2 = EntityFields(rawValue: 1 << 20)

    /// The third model (`U_MODEL3`).
    public static let model3 = EntityFields(rawValue: 1 << 21)

    /// The fourth model (`U_MODEL4`).
    public static let model4 = EntityFields(rawValue: 1 << 22)

    /// There is a fourth byte of bits (`U_MOREBITS3`).
    static let hasFourthByte = EntityFields(rawValue: 1 << 23)

    /// The place before, or a beam's far end (`U_OLDORIGIN`).
    public static let oldOrigin = EntityFields(rawValue: 1 << 24)

    /// The skin in two bytes (`U_SKIN16`).
    public static let wideSkin = EntityFields(rawValue: 1 << 25)

    /// The sound that goes on (`U_SOUND`).
    public static let sound = EntityFields(rawValue: 1 << 26)

    /// The box that stops things (`U_SOLID`).
    public static let solid = EntityFields(rawValue: 1 << 27)
}

extension EntityFields {
    /// The first number of effects, or of ways to be drawn, that id's code doesn't trust to a signed short.
    private static let signedLimit: UInt32 = 0x8000

    /// The first skin that doesn't fit into two bytes.
    private static let skinLimit: UInt32 = 0x10000

    /// Every value of an entity in the order in which the protocol sends them.
    static let table = DeltaTable<EntityState, EntityFields>(entries: [
        DeltaField(.model, \.model, .rawValue),
        DeltaField(.model2, \.model2, .rawValue),
        DeltaField(.model3, \.model3, .rawValue),
        DeltaField(.model4, \.model4, .rawValue),
        DeltaField(narrow: .narrowFrame, wide: .wideFrame, \.wideFrame, wideLimit: .max),
        DeltaField(narrow: .narrowSkin, wide: .wideSkin, \.skin, wideLimit: skinLimit),
        DeltaField(narrow: .narrowEffects, wide: .wideEffects, \.effects.bits, wideLimit: signedLimit),
        DeltaField(narrow: .narrowRenderFlags, wide: .wideRenderFlags, \.renderFlags.bits, wideLimit: signedLimit),
        DeltaField(.originX, \.origin.x, .coordinate),
        DeltaField(.originY, \.origin.y, .coordinate),
        DeltaField(.originZ, \.origin.z, .coordinate),
        DeltaField(.pitch, \.angles.x, .angle),
        DeltaField(.yaw, \.angles.y, .angle),
        DeltaField(.roll, \.angles.z, .angle),
        // The old place is never compared: a beam always has it, and so has an entity that is new.
        DeltaField(.oldOrigin, \.oldOrigin, .three(.coordinate)) { $1.renderFlags.contains(.beam) },
        DeltaField(.sound, \.sound, .rawValue),
        // An event belongs to one frame, so it is sent whenever there is one.
        DeltaField(.event, \.event, .rawValue) { $1.event != .none },
        DeltaField(.solid, \.solid, .integer),
    ])
}

extension OptionSet where RawValue == UInt32 {
    /// The bits of the set, as a number that can be changed.
    fileprivate var bits: UInt32 {
        get { rawValue }
        set { self = Self(rawValue: newValue) }
    }
}

extension EntityState {
    /// The frame as a number of the size that the table takes.
    ///
    /// It never has more than 16 bits.
    fileprivate var wideFrame: UInt32 {
        get { UInt32(frame) }
        set { frame = UInt16(truncatingIfNeeded: newValue) }
    }
}
