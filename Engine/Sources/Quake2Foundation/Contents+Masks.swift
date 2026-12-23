// SPDX-License-Identifier: GPL-2.0-or-later
// MASK_ of id's game/q_shared.h.

/// The sets that id's code asks for: what stops a player, a monster or a shot.
extension Contents {
    /// Everything (`MASK_ALL`).
    public static let everything = Contents(rawValue: -1)

    /// What is solid to anything (`MASK_SOLID`).
    public static let solidMask: Contents = [.solid, .window]

    /// What stops a living player (`MASK_PLAYERSOLID`).
    public static let playerSolidMask: Contents = [.solid, .playerClip, .window, .monster]

    /// What stops a dead player (`MASK_DEADSOLID`).
    public static let deadSolidMask: Contents = [.solid, .playerClip, .window]

    /// What stops a monster (`MASK_MONSTERSOLID`).
    public static let monsterSolidMask: Contents = [.solid, .monsterClip, .window, .monster]

    /// What one can swim in (`MASK_WATER`).
    public static let waterMask: Contents = [.water, .lava, .slime]

    /// What nobody can see through (`MASK_OPAQUE`).
    public static let opaqueMask: Contents = [.solid, .slime, .lava]

    /// What stops a shot (`MASK_SHOT`).
    public static let shotMask: Contents = [.solid, .monster, .window, .deadMonster]

    /// What carries a player along (`MASK_CURRENT`).
    public static let currentMask: Contents = [
        .currentEast, .currentNorth, .currentWest, .currentSouth, .currentUp, .currentDown,
    ]
}
