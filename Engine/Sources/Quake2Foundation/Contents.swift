// SPDX-License-Identifier: GPL-2.0-or-later
// CONTENTS_ of id's game/q_shared.h and qcommon/qfiles.h.

/// What a part of a map is filled with: rock, water, or something that only stops players (`CONTENTS_`).
///
/// ```swift
/// let isSwimmable = !leaf.contents.isDisjoint(with: [.water, .slime, .lava])
/// ```
public struct Contents: OptionSet, Sendable, Hashable, Codable {
    /// The set as id's bits.
    public let rawValue: Int32

    /// Creates a set from id's bits.
    ///
    /// Bits without a meaning are kept.
    ///
    /// - Parameter rawValue: The bits, as in a map or a texture.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// Solid: no eye is ever inside.
    public static let solid = Contents(rawValue: 0x1)

    /// Something to see through that isn't a liquid, such as glass.
    public static let window = Contents(rawValue: 0x2)

    /// A spare kind that id's maps don't use for anything.
    public static let auxiliary = Contents(rawValue: 0x4)

    /// Lava.
    public static let lava = Contents(rawValue: 0x8)

    /// Slime.
    public static let slime = Contents(rawValue: 0x10)

    /// Water.
    public static let water = Contents(rawValue: 0x20)

    /// Mist, which nothing collides with.
    public static let mist = Contents(rawValue: 0x40)

    /// A door between two areas.
    public static let areaPortal = Contents(rawValue: 0x8000)

    /// A wall for players only.
    public static let playerClip = Contents(rawValue: 0x1_0000)

    /// A wall for monsters only.
    public static let monsterClip = Contents(rawValue: 0x2_0000)

    /// A current to the east.
    public static let currentEast = Contents(rawValue: 0x4_0000)

    /// A current to the north.
    public static let currentNorth = Contents(rawValue: 0x8_0000)

    /// A current to the west.
    public static let currentWest = Contents(rawValue: 0x10_0000)

    /// A current to the south.
    public static let currentSouth = Contents(rawValue: 0x20_0000)

    /// A current upwards.
    public static let currentUp = Contents(rawValue: 0x40_0000)

    /// A current downwards.
    public static let currentDown = Contents(rawValue: 0x80_0000)

    /// The brush that marks what an object turns around.
    ///
    /// The map compiler removes it.
    public static let origin = Contents(rawValue: 0x100_0000)

    /// A living monster or player.
    ///
    /// Only the game gives it, never a map.
    public static let monster = Contents(rawValue: 0x200_0000)

    /// A dead monster or player.
    public static let deadMonster = Contents(rawValue: 0x400_0000)

    /// A brush that doesn't divide the map, so it plays no part in what can be seen from where.
    public static let detail = Contents(rawValue: 0x800_0000)

    /// A brush with a surface to see through.
    public static let translucent = Contents(rawValue: 0x1000_0000)

    /// A ladder.
    public static let ladder = Contents(rawValue: 0x2000_0000)
}
