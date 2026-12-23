// SPDX-License-Identifier: GPL-2.0-or-later
// CL_ParseMuzzleFlash and CL_ParseMuzzleFlash2 of id's client/cl_fx.c, and the MZ_ numbers of game/q_shared.h.
import Quake2Foundation

/// A weapon of a player that flashes, or something else that lights up a player (`MZ_`).
///
/// ```swift
/// PlayerFlash.railgun.rawValue  // 6
/// ```
public struct PlayerFlash: RawRepresentable, Sendable, Hashable {
    /// The number of the weapon.
    ///
    /// One without a name only gives light.
    public let rawValue: UInt8

    /// Creates a flash from id's number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    /// The blaster (`MZ_BLASTER`).
    public static let blaster = PlayerFlash(rawValue: 0)

    /// The machine gun (`MZ_MACHINEGUN`).
    public static let machineGun = PlayerFlash(rawValue: 1)

    /// The shotgun (`MZ_SHOTGUN`).
    public static let shotgun = PlayerFlash(rawValue: 2)

    /// The chaingun with one shot (`MZ_CHAINGUN1`).
    public static let chaingun1 = PlayerFlash(rawValue: 3)

    /// The chaingun with two shots (`MZ_CHAINGUN2`).
    public static let chaingun2 = PlayerFlash(rawValue: 4)

    /// The chaingun with three shots (`MZ_CHAINGUN3`).
    public static let chaingun3 = PlayerFlash(rawValue: 5)

    /// The railgun (`MZ_RAILGUN`).
    public static let railgun = PlayerFlash(rawValue: 6)

    /// The rocket launcher (`MZ_ROCKET`).
    public static let rocketLauncher = PlayerFlash(rawValue: 7)

    /// The grenade launcher (`MZ_GRENADE`).
    public static let grenadeLauncher = PlayerFlash(rawValue: 8)

    /// A player who comes in (`MZ_LOGIN`).
    public static let login = PlayerFlash(rawValue: 9)

    /// A player who leaves (`MZ_LOGOUT`).
    public static let logout = PlayerFlash(rawValue: 10)

    /// A player who is back (`MZ_RESPAWN`).
    public static let respawn = PlayerFlash(rawValue: 11)

    /// The BFG10K (`MZ_BFG`).
    public static let bfg = PlayerFlash(rawValue: 12)

    /// The super shotgun (`MZ_SSHOTGUN`).
    public static let superShotgun = PlayerFlash(rawValue: 13)

    /// The hyperblaster (`MZ_HYPERBLASTER`).
    public static let hyperblaster = PlayerFlash(rawValue: 14)

    /// Something to pick up that is back (`MZ_ITEMRESPAWN`).
    public static let itemRespawn = PlayerFlash(rawValue: 15)

    /// The Ion Ripper (`MZ_IONRIPPER`).
    public static let ionRipper = PlayerFlash(rawValue: 16)

    /// The blue hyperblaster (`MZ_BLUEHYPERBLASTER`).
    public static let blueHyperblaster = PlayerFlash(rawValue: 17)

    /// The Phalanx (`MZ_PHALANX`).
    public static let phalanx = PlayerFlash(rawValue: 18)

    /// The ETF rifle (`MZ_ETF_RIFLE`).
    public static let etfRifle = PlayerFlash(rawValue: 30)

    /// Nothing that id used (`MZ_UNUSED`).
    public static let unused = PlayerFlash(rawValue: 31)

    /// The shotgun of *Ground Zero* (`MZ_SHOTGUN2`).
    public static let shotgun2 = PlayerFlash(rawValue: 32)

    /// The plasma beam (`MZ_HEATBEAM`).
    public static let plasmaBeam = PlayerFlash(rawValue: 33)

    /// The green blaster (`MZ_BLASTER2`).
    public static let blaster2 = PlayerFlash(rawValue: 34)

    /// The disruptor (`MZ_TRACKER`).
    public static let disruptor = PlayerFlash(rawValue: 35)

    /// The antimatter bomb (`MZ_NUKE1`).
    public static let antimatterBomb = PlayerFlash(rawValue: 36)

    /// The antimatter bomb with double damage (`MZ_NUKE2`).
    public static let antimatterBomb2 = PlayerFlash(rawValue: 37)

    /// The antimatter bomb with quad damage (`MZ_NUKE4`).
    public static let antimatterBomb4 = PlayerFlash(rawValue: 38)

    /// The antimatter bomb with both (`MZ_NUKE8`).
    public static let antimatterBomb8 = PlayerFlash(rawValue: 39)
}

/// A player's weapon flashes (`svc_muzzleflash`).
///
/// ```swift
/// let flash = PlayerFlashMessage(entity: player, weapon: .railgun, isSilenced: true)
/// ```
public struct PlayerFlashMessage: Sendable, Hashable {
    /// The player.
    public let entity: EntityNumber

    /// The weapon.
    public let weapon: PlayerFlash

    /// Whether a silencer makes the shot quieter and darker (`MZ_SILENCED`).
    public let isSilenced: Bool

    /// The bit of the silencer.
    private static let silencedBit: UInt8 = 128

    /// Creates a flash.
    ///
    /// - Parameters:
    ///   - entity: The player.
    ///   - weapon: The weapon.
    ///   - isSilenced: Whether a silencer is on it.
    public init(entity: EntityNumber, weapon: PlayerFlash, isSilenced: Bool = false) {
        self.entity = entity
        self.weapon = weapon
        self.isSilenced = isSilenced
    }

    /// Reads a flash behind its first byte.
    ///
    /// - Parameter message: The message.
    /// - Throws: `MalformedDataError` if there is no such entity, or the message ends first.
    init(from message: inout MessageReader) throws(MalformedDataError) {
        entity = try message.readFlashingEntity()
        let number = try message.readInteger(as: UInt8.self)
        weapon = PlayerFlash(rawValue: number & ~Self.silencedBit)
        isSilenced = number & Self.silencedBit != 0
    }

    /// Writes the flash behind its first byte.
    ///
    /// - Parameter message: The message.
    func write(to message: inout MessageWriter) {
        message.write(entity)
        message.write(weapon.rawValue | (isSilenced ? Self.silencedBit : 0))
    }
}

/// A monster's weapon flashes (`svc_muzzleflash2`).
///
/// ```swift
/// let flash = MonsterFlashMessage(entity: tank, number: MonsterWeapon.tankRocket.flashes[0])
/// ```
public struct MonsterFlashMessage: Sendable, Hashable {
    /// The monster.
    public let entity: EntityNumber

    /// Which place on it flashes.
    public let number: MonsterFlash

    /// Creates a flash.
    ///
    /// - Parameters:
    ///   - entity: The monster.
    ///   - number: Which place on it flashes.
    public init(entity: EntityNumber, number: MonsterFlash) {
        self.entity = entity
        self.number = number
    }

    /// Reads a flash behind its first byte.
    ///
    /// - Parameter message: The message.
    /// - Throws: `MalformedDataError` if there is no such entity or flash, or the message ends first.
    init(from message: inout MessageReader) throws(MalformedDataError) {
        entity = try message.readFlashingEntity()
        let number = try message.readInteger(as: UInt8.self)
        guard let flash = MonsterFlash(rawValue: number) else {
            throw message.malformed("there is no monster flash \(number)")
        }
        self.number = flash
    }

    /// Writes the flash behind its first byte.
    ///
    /// - Parameter message: The message.
    func write(to message: inout MessageWriter) {
        message.write(entity)
        message.write(number.rawValue)
    }
}

extension MessageReader {
    /// Reads the number of the entity whose weapon flashes.
    ///
    /// - Returns: The number.
    /// - Throws: `MalformedDataError` if it is the world or doesn't exist, or the message ends first.
    fileprivate mutating func readFlashingEntity() throws(MalformedDataError) -> EntityNumber {
        let entity = try readEntityNumber()
        guard entity != .world else { throw malformed("the world has no weapon") }
        return entity
    }
}
