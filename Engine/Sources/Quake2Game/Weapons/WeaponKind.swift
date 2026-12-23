// SPDX-License-Identifier: GPL-2.0-or-later
// The weapon functions of itemlist (weaponthink), and their frames in id's game/p_weapon.c.

/// How a weapon works (`weaponthink`).
///
/// ```swift
/// if items[weapon].weapon == .handGrenade { cook() }
/// ```
public enum WeaponKind: Sendable, Hashable {
    /// The blaster (`Weapon_Blaster`).
    case blaster

    /// The shotgun (`Weapon_Shotgun`).
    case shotgun

    /// The super shotgun (`Weapon_SuperShotgun`).
    case superShotgun

    /// The machine gun (`Weapon_Machinegun`).
    case machineGun

    /// The chaingun (`Weapon_Chaingun`).
    case chaingun

    /// Grenades that are thrown (`Weapon_Grenade`).
    case handGrenade

    /// The grenade launcher (`Weapon_GrenadeLauncher`).
    case grenadeLauncher

    /// The rocket launcher (`Weapon_RocketLauncher`).
    case rocketLauncher

    /// The hyperblaster (`Weapon_HyperBlaster`).
    case hyperblaster

    /// The railgun (`Weapon_Railgun`).
    case railgun

    /// The BFG10K (`Weapon_BFG`).
    case bfg

    /// A weapon that a mission pack brings.
    case added(AddedAction)
}

/// The pictures of a weapon in the player's hands, and what happens in which (the arguments of `Weapon_Generic`).
///
/// The pictures of a weapon follow each other: taking it up, firing, waiting, and putting it away.
///
/// ```swift
/// let blaster = WeaponCycle(
///     activationEnd: 4, fireEnd: 8, idleEnd: 52, dropEnd: 55, pauses: [19, 32], shots: [5])
/// ```
public struct WeaponCycle: Sendable, Hashable {
    /// The last picture of taking it up (`FRAME_ACTIVATE_LAST`).
    public var activationEnd: UInt8

    /// The last picture of firing (`FRAME_FIRE_LAST`).
    public var fireEnd: UInt8

    /// The last picture of waiting (`FRAME_IDLE_LAST`).
    public var idleEnd: UInt8

    /// The last picture of putting it away (`FRAME_DEACTIVATE_LAST`).
    public var dropEnd: UInt8

    /// The pictures of waiting that stay for a while (`pause_frames`).
    public var pauses: [UInt8]

    /// The pictures of firing in which something is done (`fire_frames`).
    public var shots: [UInt8]

    /// The first picture of firing (`FRAME_FIRE_FIRST`).
    var fireStart: UInt8 { activationEnd + 1 }

    /// The first picture of waiting (`FRAME_IDLE_FIRST`).
    var idleStart: UInt8 { fireEnd + 1 }

    /// The first picture of putting it away (`FRAME_DEACTIVATE_FIRST`).
    var dropStart: UInt8 { idleEnd + 1 }

    /// Creates a cycle.
    ///
    /// - Parameters:
    ///   - activationEnd: The last picture of taking it up.
    ///   - fireEnd: The last picture of firing.
    ///   - idleEnd: The last picture of waiting.
    ///   - dropEnd: The last picture of putting it away.
    ///   - pauses: The pictures of waiting that stay for a while.
    ///   - shots: The pictures of firing in which something is done.
    public init(
        activationEnd: UInt8, fireEnd: UInt8, idleEnd: UInt8, dropEnd: UInt8, pauses: [UInt8], shots: [UInt8]
    ) {
        self.activationEnd = activationEnd
        self.fireEnd = fireEnd
        self.idleEnd = idleEnd
        self.dropEnd = dropEnd
        self.pauses = pauses
        self.shots = shots
    }

    /// The blaster's.
    static let blaster = WeaponCycle(
        activationEnd: 4, fireEnd: 8, idleEnd: 52, dropEnd: 55, pauses: [19, 32], shots: [5])

    /// The shotgun's.
    static let shotgun = WeaponCycle(
        activationEnd: 7, fireEnd: 18, idleEnd: 36, dropEnd: 39, pauses: [22, 28, 34], shots: [8, 9])

    /// The super shotgun's.
    static let superShotgun = WeaponCycle(
        activationEnd: 6, fireEnd: 17, idleEnd: 57, dropEnd: 61, pauses: [29, 42, 57], shots: [7])

    /// The machine gun's.
    static let machineGun = WeaponCycle(
        activationEnd: 3, fireEnd: 5, idleEnd: 45, dropEnd: 49, pauses: [23, 45], shots: [4, 5])

    /// The chaingun's.
    static let chaingun = WeaponCycle(
        activationEnd: 4, fireEnd: 31, idleEnd: 61, dropEnd: 64, pauses: [38, 43, 51, 61], shots: Array(5...21))

    /// The grenade launcher's.
    static let grenadeLauncher = WeaponCycle(
        activationEnd: 5, fireEnd: 16, idleEnd: 59, dropEnd: 64, pauses: [34, 51, 59], shots: [6])

    /// The rocket launcher's.
    static let rocketLauncher = WeaponCycle(
        activationEnd: 4, fireEnd: 12, idleEnd: 50, dropEnd: 54, pauses: [25, 33, 42, 50], shots: [5])

    /// The hyperblaster's.
    static let hyperblaster = WeaponCycle(
        activationEnd: 5, fireEnd: 20, idleEnd: 49, dropEnd: 53, pauses: [], shots: Array(6...11))

    /// The railgun's.
    static let railgun = WeaponCycle(
        activationEnd: 3, fireEnd: 18, idleEnd: 56, dropEnd: 61, pauses: [56], shots: [4])

    /// The BFG10K's.
    static let bfg = WeaponCycle(
        activationEnd: 8, fireEnd: 32, idleEnd: 55, dropEnd: 58, pauses: [39, 45, 50, 55], shots: [9, 17])
}
