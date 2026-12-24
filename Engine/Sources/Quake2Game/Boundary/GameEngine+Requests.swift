// SPDX-License-Identifier: GPL-2.0-or-later
// The macros and usual arguments with which id's game calls game_import_t.
import Quake2Commands
import Quake2Foundation
import Quake2Networking

extension GameEngine {
    /// Prints a line on the server's console (`gi.dprintf`).
    ///
    /// - Parameter text: The text, with its new line.
    mutating func log(_ text: String) {
        print(text, to: nil, level: .low)
    }

    /// Returns the number that a console variable holds, or 0 if there is none.
    ///
    /// - Parameter name: The variable's name.
    /// - Returns: The number.
    func value(of name: String) -> Float {
        variables[name]?.value ?? 0
    }

    /// A Boolean value that indicates whether the players fight each other (`deathmatch`).
    var isDeathmatch: Bool { value(of: "deathmatch") != 0 }

    /// A Boolean value that indicates whether the players play together (`coop`).
    var isCooperative: Bool { value(of: "coop") != 0 }

    /// The rules that the server's operator chose for a deathmatch (`dmflags`).
    var deathmatchRules: DeathmatchRules {
        DeathmatchRules(rawValue: Int32(truncatingLikeX86: Double(value(of: "dmflags"))))
    }

    /// Shows a text in the middle of a player's screen (`gi.centerprintf`).
    ///
    /// - Parameters:
    ///   - text: The text.
    ///   - player: The player's entity.
    mutating func showInCenter(_ text: String, to player: EntityNumber) {
        send(.centerPrint(text), toPlayer: player, isReliable: true)
    }

    /// Plays a sound file as an entity's (`gi.sound`).
    ///
    /// - Parameters:
    ///   - name: The file in the folder `sound`.
    ///   - entity: The entity.
    ///   - channel: Which of the entity's sounds it replaces.
    ///   - attenuation: How fast it fades with the distance: 1 as usual, 2 for monsters that have nothing to do, 0 to
    ///     be heard everywhere.
    mutating func play(
        _ name: String, of entity: EntityNumber, on channel: SoundChannel = .automatic, attenuation: Float = 1
    ) {
        play(SoundRequest(soundIndex(named: name), of: entity, on: channel, attenuation: attenuation))
    }

    /// Copies an entity's place in the map and links it there.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - origin: The place.
    mutating func move(_ number: EntityNumber, to origin: SIMD3<Float>) {
        self[number].state.origin = origin
        link(number)
    }
}

/// The rules of a deathmatch that the server's operator can choose (`DF_`).
///
/// ```swift
/// if engine.deathmatchRules.contains(.noHealth) { return }
/// ```
public struct DeathmatchRules: OptionSet, Sendable, Hashable {
    /// The rules as the number in `dmflags`.
    public let rawValue: Int32

    /// Creates rules from the number in `dmflags`.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// There is no health to pick up (`DF_NO_HEALTH`).
    public static let noHealth = DeathmatchRules(rawValue: 1)

    /// There are no power-ups (`DF_NO_ITEMS`).
    public static let noPowerUps = DeathmatchRules(rawValue: 2)

    /// Weapons stay when they are picked up (`DF_WEAPONS_STAY`).
    public static let weaponsStay = DeathmatchRules(rawValue: 4)

    /// Falls don't hurt (`DF_NO_FALLING`).
    public static let noFallingDamage = DeathmatchRules(rawValue: 8)

    /// Power-ups work as soon as they are picked up (`DF_INSTANT_ITEMS`).
    public static let instantPowerUps = DeathmatchRules(rawValue: 0x10)

    /// The map stays the same (`DF_SAME_LEVEL`).
    public static let sameLevel = DeathmatchRules(rawValue: 0x20)

    /// Players with the same skin are a team (`DF_SKINTEAMS`).
    public static let skinTeams = DeathmatchRules(rawValue: 0x40)

    /// Players with the same model are a team (`DF_MODELTEAMS`).
    public static let modelTeams = DeathmatchRules(rawValue: 0x80)

    /// Players of a team can't hurt each other (`DF_NO_FRIENDLY_FIRE`).
    public static let noFriendlyFire = DeathmatchRules(rawValue: 0x100)

    /// Players come back at the start that is farthest from the others (`DF_SPAWN_FARTHEST`).
    public static let farthestStart = DeathmatchRules(rawValue: 0x200)

    /// The dead come back without pressing a key (`DF_FORCE_RESPAWN`).
    public static let forcesRespawn = DeathmatchRules(rawValue: 0x400)

    /// There is no armour (`DF_NO_ARMOR`).
    public static let noArmor = DeathmatchRules(rawValue: 0x800)

    /// The map's exits work (`DF_ALLOW_EXIT`).
    public static let allowsExit = DeathmatchRules(rawValue: 0x1000)

    /// Ammunition isn't used up (`DF_INFINITE_AMMO`).
    public static let infiniteAmmunition = DeathmatchRules(rawValue: 0x2000)

    /// Players who die leave their quadruple damage behind (`DF_QUAD_DROP`).
    public static let dropsQuad = DeathmatchRules(rawValue: 0x4000)

    /// Everyone sees equally wide (`DF_FIXED_FOV`).
    public static let fixedFieldOfView = DeathmatchRules(rawValue: 0x8000)
}
