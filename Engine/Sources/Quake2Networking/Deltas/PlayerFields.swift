// SPDX-License-Identifier: GPL-2.0-or-later
// The PS_ bits of id's qcommon/qcommon.h, and the order in which SV_WritePlayerstateToClient sends what they
// announce.
import Quake2Collision

/// Which values of a player's state a message brings (`PS_`).
///
/// ```swift
/// delta.fields.contains(.viewAngles)
/// ```
public struct PlayerFields: OptionSet, Sendable, Hashable {
    /// The set as id's bits.
    public let rawValue: UInt16

    /// Creates a set from id's bits.
    ///
    /// - Parameter rawValue: The bits. The last one announces nothing.
    public init(rawValue: UInt16) {
        self.rawValue = rawValue
    }

    /// How the player moves (`PS_M_TYPE`).
    public static let movementKind = PlayerFields(rawValue: 1 << 0)

    /// The place (`PS_M_ORIGIN`).
    public static let origin = PlayerFields(rawValue: 1 << 1)

    /// The speed (`PS_M_VELOCITY`).
    public static let velocity = PlayerFields(rawValue: 1 << 2)

    /// The timer of the flags (`PS_M_TIME`).
    public static let timer = PlayerFields(rawValue: 1 << 3)

    /// The flags of the movement (`PS_M_FLAGS`).
    public static let movementFlags = PlayerFields(rawValue: 1 << 4)

    /// The gravity (`PS_M_GRAVITY`).
    public static let gravity = PlayerFields(rawValue: 1 << 5)

    /// What is added to the commands' angles (`PS_M_DELTA_ANGLES`).
    public static let angleOffsets = PlayerFields(rawValue: 1 << 6)

    /// Where the eyes are (`PS_VIEWOFFSET`).
    public static let viewOffset = PlayerFields(rawValue: 1 << 7)

    /// Where the player looks (`PS_VIEWANGLES`).
    public static let viewAngles = PlayerFields(rawValue: 1 << 8)

    /// The kick of the view (`PS_KICKANGLES`).
    public static let kickAngles = PlayerFields(rawValue: 1 << 9)

    /// The color over the view (`PS_BLEND`).
    public static let blend = PlayerFields(rawValue: 1 << 10)

    /// The width of the view (`PS_FOV`).
    public static let fieldOfView = PlayerFields(rawValue: 1 << 11)

    /// The weapon in the hand (`PS_WEAPONINDEX`).
    public static let weapon = PlayerFields(rawValue: 1 << 12)

    /// The weapon's frame, place and angles (`PS_WEAPONFRAME`).
    public static let weaponFrame = PlayerFields(rawValue: 1 << 13)

    /// How the view is drawn (`PS_RDFLAGS`).
    public static let viewFlags = PlayerFields(rawValue: 1 << 14)

    /// Every value of a player's state but the statistics, in the order in which the protocol sends them.
    ///
    /// The three values of ``weaponFrame`` share its bit, so a change of any of them sends all. id's code looked
    /// only at the frame, and the weapon stood still in the hand of a walking player (bug B-5.2).
    static let table = DeltaTable<PlayerState, PlayerFields>(entries: [
        DeltaField(.movementKind, \.movement.kind, .rawValue),
        DeltaField(.origin, \.movement.origin, .three(.integer)),
        DeltaField(.velocity, \.movement.velocity, .three(.integer)),
        DeltaField(.timer, \.movement.timer, .integer),
        DeltaField(.movementFlags, \.movement.flags, .rawValue),
        DeltaField(.gravity, \.movement.gravity, .integer),
        DeltaField(.angleOffsets, \.movement.angleOffsets, .three(.integer)),
        DeltaField(.viewOffset, \.viewOffset, .three(.quarters)),
        DeltaField(.viewAngles, \.viewAngles, .three(.preciseAngle)),
        DeltaField(.kickAngles, \.kickAngles, .three(.limitedQuarters)),
        // id's server sends the weapon in every frame, changed or not.
        DeltaField(.weapon, \.gunModel, .rawValue) { _, _ in true },
        DeltaField(.weaponFrame, \.gunFrame, .integer),
        DeltaField(.weaponFrame, \.gunOffset, .three(.quarters)),
        DeltaField(.weaponFrame, \.gunAngles, .three(.quarters)),
        DeltaField(.blend, \.blend, .four(.share)),
        DeltaField(.fieldOfView, \.fieldOfView, .whole),
        DeltaField(.viewFlags, \.viewFlags, .rawValue),
    ])
}
