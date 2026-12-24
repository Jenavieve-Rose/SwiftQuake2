// SPDX-License-Identifier: GPL-2.0-or-later
// The EF_ bits of id's game/q_shared.h.

/// What goes on around an entity: trails, lights, shells and simple animations (`EF_`).
///
/// ```swift
/// state.effects = [.rocket]
/// ```
public struct EntityEffects: OptionSet, Sendable, Hashable, Codable {
    /// The set as id's bits.
    public let rawValue: UInt32

    /// Creates a set from id's bits.
    ///
    /// - Parameter rawValue: The bits. Those without a name are kept.
    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    /// Turns around, as things to pick up do (`EF_ROTATE`).
    public static let rotates = EntityEffects(rawValue: 1)

    /// Leaves a trail of blood (`EF_GIB`).
    public static let gib = EntityEffects(rawValue: 2)

    /// Glows and leaves the trail of a blaster bolt (`EF_BLASTER`).
    public static let blaster = EntityEffects(rawValue: 8)

    /// Glows and leaves the trail of a rocket (`EF_ROCKET`).
    public static let rocket = EntityEffects(rawValue: 0x10)

    /// Leaves the trail of a grenade (`EF_GRENADE`).
    public static let grenade = EntityEffects(rawValue: 0x20)

    /// Glows like a shot of the hyperblaster (`EF_HYPERBLASTER`).
    public static let hyperblaster = EntityEffects(rawValue: 0x40)

    /// Glows and sparkles like the ball of the BFG10K (`EF_BFG`).
    public static let bfg = EntityEffects(rawValue: 0x80)

    /// Is inside a shell, whose color is in the ``RenderFlags`` (`EF_COLOR_SHELL`).
    public static let colorShell = EntityEffects(rawValue: 0x100)

    /// Has a power screen in front of it (`EF_POWERSCREEN`).
    public static let powerScreen = EntityEffects(rawValue: 0x200)

    /// Changes between frames 0 and 1 twice a second (`EF_ANIM01`).
    public static let animatesFirstTwo = EntityEffects(rawValue: 0x400)

    /// Changes between frames 2 and 3 twice a second (`EF_ANIM23`).
    public static let animatesNextTwo = EntityEffects(rawValue: 0x800)

    /// Runs through all its frames, two each second (`EF_ANIM_ALL`).
    public static let animatesAll = EntityEffects(rawValue: 0x1000)

    /// Runs through all its frames, ten each second (`EF_ANIM_ALLFAST`).
    public static let animatesAllFast = EntityEffects(rawValue: 0x2000)

    /// Has flies around it (`EF_FLIES`).
    public static let flies = EntityEffects(rawValue: 0x4000)

    /// Has the shell of the quad damage (`EF_QUAD`).
    public static let quad = EntityEffects(rawValue: 0x8000)

    /// Has the shell of the invulnerability (`EF_PENT`).
    public static let invulnerable = EntityEffects(rawValue: 0x1_0000)

    /// Is a fountain of particles (`EF_TELEPORTER`).
    public static let teleporter = EntityEffects(rawValue: 0x2_0000)

    /// Carries the red flag (`EF_FLAG1`).
    public static let redFlag = EntityEffects(rawValue: 0x4_0000)

    /// Carries the blue flag (`EF_FLAG2`).
    public static let blueFlag = EntityEffects(rawValue: 0x8_0000)

    /// Glows and leaves the trail of the Ion Ripper (`EF_IONRIPPER`).
    public static let ionRipper = EntityEffects(rawValue: 0x10_0000)

    /// Leaves a green trail (`EF_GREENGIB`).
    public static let greenGib = EntityEffects(rawValue: 0x20_0000)

    /// Glows blue like a shot of the blue hyperblaster (`EF_BLUEHYPERBLASTER`).
    public static let blueHyperblaster = EntityEffects(rawValue: 0x40_0000)

    /// Has turning lights (`EF_SPINNINGLIGHTS`).
    public static let spinningLights = EntityEffects(rawValue: 0x80_0000)

    /// Glows like the plasma of the Phalanx (`EF_PLASMA`).
    public static let plasma = EntityEffects(rawValue: 0x100_0000)

    /// Glows and sparkles like a trap (`EF_TRAP`).
    public static let trap = EntityEffects(rawValue: 0x200_0000)

    /// Leaves the trail of the disruptor (`EF_TRACKER`).
    public static let tracker = EntityEffects(rawValue: 0x400_0000)

    /// Has the shell of the double damage (`EF_DOUBLE`).
    public static let double = EntityEffects(rawValue: 0x800_0000)

    /// Is a sphere that one can see through (`EF_SPHERETRANS`).
    public static let transparentSphere = EntityEffects(rawValue: 0x1000_0000)

    /// Leaves the trail of the tag token (`EF_TAGTRAIL`).
    public static let tagTrail = EntityEffects(rawValue: 0x2000_0000)

    /// Has the shell of the half damage (`EF_HALF_DAMAGE`).
    public static let halfDamage = EntityEffects(rawValue: 0x4000_0000)

    /// Leaves a dark cloud, as one hit by the disruptor does (`EF_TRACKERTRAIL`).
    public static let trackerTrail = EntityEffects(rawValue: 0x8000_0000)
}
