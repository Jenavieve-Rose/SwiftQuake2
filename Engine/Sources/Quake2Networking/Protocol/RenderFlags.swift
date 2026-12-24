// SPDX-License-Identifier: GPL-2.0-or-later
// The RF_ and RDF_ bits of id's game/q_shared.h.

/// How an entity is drawn (`RF_`).
///
/// ```swift
/// state.renderFlags = [.beam, .translucent]
/// ```
public struct RenderFlags: OptionSet, Sendable, Hashable, Codable {
    /// The set as id's bits.
    public let rawValue: UInt32

    /// Creates a set from id's bits.
    ///
    /// - Parameter rawValue: The bits. Those without a name are kept.
    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    /// Is never quite dark (`RF_MINLIGHT`).
    public static let minimumLight = RenderFlags(rawValue: 1)

    /// Is the player who looks, and so is not drawn (`RF_VIEWERMODEL`).
    public static let viewerModel = RenderFlags(rawValue: 2)

    /// Is the weapon in the hand of the player who looks (`RF_WEAPONMODEL`).
    public static let weaponModel = RenderFlags(rawValue: 4)

    /// Is as bright as can be (`RF_FULLBRIGHT`).
    public static let fullBright = RenderFlags(rawValue: 8)

    /// Is drawn closer than it is, so that no wall cuts it (`RF_DEPTHHACK`).
    public static let depthHack = RenderFlags(rawValue: 0x10)

    /// Lets what is behind it through (`RF_TRANSLUCENT`).
    public static let translucent = RenderFlags(rawValue: 0x20)

    /// Moves from its old place to the new one with its frames (`RF_FRAMELERP`).
    public static let interpolatesOrigin = RenderFlags(rawValue: 0x40)

    /// Is a beam from its place to its old place (`RF_BEAM`).
    public static let beam = RenderFlags(rawValue: 0x80)

    /// Has a picture of the server's list as its skin (`RF_CUSTOMSKIN`).
    public static let customSkin = RenderFlags(rawValue: 0x100)

    /// Gets brighter and darker, as things to pick up do (`RF_GLOW`).
    public static let glows = RenderFlags(rawValue: 0x200)

    /// Has a red shell (`RF_SHELL_RED`).
    public static let redShell = RenderFlags(rawValue: 0x400)

    /// Has a green shell (`RF_SHELL_GREEN`).
    public static let greenShell = RenderFlags(rawValue: 0x800)

    /// Has a blue shell (`RF_SHELL_BLUE`).
    public static let blueShell = RenderFlags(rawValue: 0x1000)

    /// Is red when seen through the infrared goggles (`RF_IR_VISIBLE`).
    public static let infraredVisible = RenderFlags(rawValue: 0x8000)

    /// Has the shell of the double damage (`RF_SHELL_DOUBLE`).
    public static let doubleShell = RenderFlags(rawValue: 0x1_0000)

    /// Has the shell of the half damage (`RF_SHELL_HALF_DAM`).
    public static let halfDamageShell = RenderFlags(rawValue: 0x2_0000)

    /// Is in disguise (`RF_USE_DISGUISE`).
    public static let disguise = RenderFlags(rawValue: 0x4_0000)
}

/// How a player's whole view is drawn (`RDF_`).
///
/// ```swift
/// state.viewFlags = [.underWater]
/// ```
public struct ViewFlags: OptionSet, Sendable, Hashable, Codable {
    /// The set as id's bits.
    public let rawValue: UInt8

    /// Creates a set from id's bits.
    ///
    /// - Parameter rawValue: The bits. Those without a name are kept.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    /// The picture sways, as under water (`RDF_UNDERWATER`).
    public static let underWater = ViewFlags(rawValue: 1)

    /// There is no map to draw, as in the menu that shows the player (`RDF_NOWORLDMODEL`).
    public static let noWorld = ViewFlags(rawValue: 2)

    /// The player looks through the infrared goggles (`RDF_IRGOGGLES`).
    public static let infraredGoggles = ViewFlags(rawValue: 4)

    /// The player looks through the ultraviolet goggles (`RDF_UVGOGGLES`).
    public static let ultravioletGoggles = ViewFlags(rawValue: 8)
}
