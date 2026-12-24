// SPDX-License-Identifier: GPL-2.0-or-later
// weaponstate_t, the fields of gclient_s for weapons and keys, and BUTTON_, of id's game/g_local.h and q_shared.h.
public import Quake2Networking

/// What a player's weapon is doing (`weaponstate_t`).
///
/// ```swift
/// if record.weaponry.phase == .ready { fire() }
/// ```
public enum WeaponPhase: Int32, Sendable, Codable {
    /// It waits for the trigger (`WEAPON_READY`).
    case ready = 0

    /// It is being taken up (`WEAPON_ACTIVATING`).
    case activating = 1

    /// It is being put away (`WEAPON_DROPPING`).
    case dropping = 2

    /// It fires (`WEAPON_FIRING`).
    case firing = 3
}

/// What the game remembers of the weapon in a player's hands.
///
/// ```swift
/// world[player: number]?.weaponry.nextWeapon = items.index(named: "Shotgun")
/// ```
public struct PlayerWeaponry: Sendable, Hashable, Codable {
    /// What the weapon is doing (`weaponstate`).
    public var phase = WeaponPhase.ready

    /// The weapon that the player is about to take up (`newweapon`).
    public var nextWeapon: ItemIndex?

    /// The ammunition that the weapon uses, or `nil` for none (`ammo_index`).
    public var ammunition: ItemIndex?

    /// Whether the weapon has had its turn in this frame, because the player pressed the trigger (`weapon_thunk`).
    public var hasActed = false

    /// How often the machine gun has fired without a pause, which raises it (`machinegun_shots`).
    public var machineGunShots: Int32 = 0

    /// When a grenade in the hand goes off, or 0 if none is live (`grenade_time`).
    public var grenadeTime: Float = 0

    /// Whether a grenade went off in the hand (`grenade_blew_up`).
    public var grenadeBlewUp = false

    /// The sound that the weapon makes all the time (`weapon_sound`).
    public var sound = SoundIndex.none

    /// How many more shots are silent (`silencer_shots`).
    public var silencedShots: Int32 = 0

    /// Creates the state of a player without a weapon.
    public init() {}
}

/// The keys of a player that the game looks at (`BUTTON_`).
///
/// ```swift
/// if record.latchedButtons.contains(.attack) { fire() }
/// ```
public struct PlayerButtons: OptionSet, Sendable, Hashable, Codable {
    /// The keys as id's bits.
    public let rawValue: UInt8

    /// Creates a set of keys from id's bits.
    ///
    /// - Parameter rawValue: The bits.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    /// The trigger (`BUTTON_ATTACK`).
    public static let attack = PlayerButtons(rawValue: 1)

    /// The key for using things, which the game ignores (`BUTTON_USE`).
    public static let use = PlayerButtons(rawValue: 2)

    /// Any key at all (`BUTTON_ANY`).
    public static let any = PlayerButtons(rawValue: 128)
}

/// Which hand holds a player's weapon (`RIGHT_HANDED` and the others).
///
/// ```swift
/// world[player: number]?.belongings.hand = .left
/// ```
public enum Handedness: Int32, Sendable, Codable {
    /// The right hand (`RIGHT_HANDED`).
    case right = 0

    /// The left hand (`LEFT_HANDED`).
    case left = 1

    /// Both, so that shots start in the middle and no weapon is drawn (`CENTER_HANDED`).
    case center = 2

    /// Creates a hand from a player's setting.
    ///
    /// - Parameter number: The setting. Any number that id doesn't name is the right hand, as in id's code.
    public init(setting number: Int32) {
        self = Handedness(rawValue: number) ?? .right
    }
}

/// When a player last spoke, by which the game stops those who talk too much (`flood_when` and the others).
///
/// ```swift
/// if record.chat.silencedUntil > level.time { return }
/// ```
public struct ChatHistory: Sendable, Hashable, Codable {
    /// How many times are kept (the size of `flood_when`).
    public static let capacity = 10

    /// Until when the player may not speak (`flood_locktill`).
    public var silencedUntil: Float = 0

    /// When the player spoke, in a ring (`flood_when`).
    public var times = [Float](repeating: 0, count: capacity)

    /// The place in ``times`` of the last message (`flood_whenhead`).
    public var head = 0

    /// Creates the history of a player who hasn't spoken.
    public init() {}
}
