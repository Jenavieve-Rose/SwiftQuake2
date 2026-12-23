// SPDX-License-Identifier: GPL-2.0-or-later
// The MZ2_ numbers of id's game/q_shared.h.

/// A place on a monster from which it shoots, by its number in the protocol, from 1 to 210 (`MZ2_`).
///
/// ```swift
/// MonsterWeapon.tankRocket.flashes[2]  // number 25, MZ2_TANK_ROCKET_3
/// ```
public struct MonsterFlash: RawRepresentable, Sendable, Hashable {
    /// The number, or 0 for a flash at the monster's feet that belongs to no weapon.
    public let rawValue: UInt8

    /// How many numbers there are, without 0.
    public static let count = 210

    /// Creates a flash if there is one with the number.
    ///
    /// id's client looked the number up without a check, so a larger one read past its table (bug B-5.4).
    ///
    /// - Parameter rawValue: The number.
    public init?(rawValue: UInt8) {
        guard rawValue <= Self.count else { return nil }
        self.rawValue = rawValue
    }

    /// The weapon that flashes.
    ///
    /// - Complexity: O(*n*), where *n* is the number of flashes.
    public var weapon: MonsterWeapon? {
        MonsterWeapon.allCases.first { $0.numbers.contains(rawValue) }
    }
}

/// A weapon of a monster, with every place from which it can flash.
///
/// ```swift
/// for flash in MonsterWeapon.chickRocket.flashes { print(flash.rawValue) }  // 57
/// ```
public enum MonsterWeapon: Sendable, CaseIterable {
    /// A tank's blaster (`MZ2_TANK_BLASTER_…`).
    case tankBlaster

    /// A tank's machine gun, which sweeps (`MZ2_TANK_MACHINEGUN_…`).
    case tankMachineGun

    /// A tank's rockets (`MZ2_TANK_ROCKET_…`).
    case tankRocket

    /// An infantry's machine gun, also while it dies (`MZ2_INFANTRY_MACHINEGUN_…`).
    case infantryMachineGun

    /// A light guard's blaster (`MZ2_SOLDIER_BLASTER_…`).
    case soldierBlaster

    /// A shotgun guard's shotgun (`MZ2_SOLDIER_SHOTGUN_…`).
    case soldierShotgun

    /// A machine gun guard's machine gun (`MZ2_SOLDIER_MACHINEGUN_…`).
    case soldierMachineGun

    /// A gunner's machine gun (`MZ2_GUNNER_MACHINEGUN_…`).
    case gunnerMachineGun

    /// A gunner's grenades (`MZ2_GUNNER_GRENADE_…`).
    case gunnerGrenade

    /// An iron maiden's rockets (`MZ2_CHICK_ROCKET_…`).
    case chickRocket

    /// A flyer's blasters (`MZ2_FLYER_BLASTER_…`).
    case flyerBlaster

    /// A medic's blaster (`MZ2_MEDIC_BLASTER_…`).
    case medicBlaster

    /// A gladiator's railgun (`MZ2_GLADIATOR_RAILGUN_…`).
    case gladiatorRailgun

    /// An icarus's blaster (`MZ2_HOVER_BLASTER_…`).
    case hoverBlaster

    /// An actor's machine gun (`MZ2_ACTOR_MACHINEGUN_…`).
    case actorMachineGun

    /// A supertank's machine gun (`MZ2_SUPERTANK_MACHINEGUN_…`).
    case supertankMachineGun

    /// A supertank's rockets (`MZ2_SUPERTANK_ROCKET_…`).
    case supertankRocket

    /// The left machine gun of a hornet (`MZ2_BOSS2_MACHINEGUN_L…`).
    case boss2MachineGunLeft

    /// A hornet's rockets (`MZ2_BOSS2_ROCKET_…`).
    case boss2Rocket

    /// A technician's blaster (`MZ2_FLOAT_BLASTER_…`).
    case floatBlaster

    /// The Makron's BFG10K (`MZ2_MAKRON_BFG`).
    case makronBFG

    /// The Makron's hyperblaster, which sweeps (`MZ2_MAKRON_BLASTER_…`).
    case makronBlaster

    /// The Makron's railgun (`MZ2_MAKRON_RAILGUN_…`).
    case makronRailgun

    /// The left machine gun of Jorg (`MZ2_JORG_MACHINEGUN_L…`).
    case jorgMachineGunLeft

    /// The right machine gun of Jorg (`MZ2_JORG_MACHINEGUN_R…`).
    case jorgMachineGunRight

    /// Jorg's BFG10K (`MZ2_JORG_BFG_…`).
    case jorgBFG

    /// The right machine gun of a hornet (`MZ2_BOSS2_MACHINEGUN_R…`).
    case boss2MachineGunRight

    /// The left machine gun of a carrier (`MZ2_CARRIER_MACHINEGUN_L…`).
    case carrierMachineGunLeft

    /// The right machine gun of a carrier (`MZ2_CARRIER_MACHINEGUN_R…`).
    case carrierMachineGunRight

    /// A carrier's grenades (`MZ2_CARRIER_GRENADE`).
    case carrierGrenade

    /// A turret's machine gun (`MZ2_TURRET_MACHINEGUN`).
    case turretMachineGun

    /// A turret's rockets (`MZ2_TURRET_ROCKET`).
    case turretRocket

    /// A turret's blaster (`MZ2_TURRET_BLASTER`).
    case turretBlaster

    /// A stalker's blaster (`MZ2_STALKER_BLASTER`).
    case stalkerBlaster

    /// A daedalus's blaster (`MZ2_DAEDALUS_BLASTER`).
    case daedalusBlaster

    /// A carrier's railgun (`MZ2_CARRIER_RAILGUN`).
    case carrierRailgun

    /// The black widow's disruptor (`MZ2_WIDOW_DISRUPTOR`).
    case widowDisruptor

    /// The black widow's blaster, straight ahead (`MZ2_WIDOW_BLASTER`).
    case widowBlaster

    /// The black widow's railgun (`MZ2_WIDOW_RAIL`).
    case widowRail

    /// The black widow's plasma beam (`MZ2_WIDOW_PLASMABEAM`).
    case widowPlasmaBeam

    /// The black widow's railgun, to the left (`MZ2_WIDOW_RAIL_LEFT`).
    case widowRailLeft

    /// The black widow's railgun, to the right (`MZ2_WIDOW_RAIL_RIGHT`).
    case widowRailRight

    /// The black widow's blaster, which sweeps (`MZ2_WIDOW_BLASTER_SWEEP_…`).
    case widowBlasterSweep

    /// The black widow's blaster while she turns, from 100 degrees right to 70 left (`MZ2_WIDOW_BLASTER_100` to `…_70L`).
    case widowBlasterTurn

    /// The black widow's blaster while she runs (`MZ2_WIDOW_RUN_…`).
    case widowRun

    /// A carrier's rockets (`MZ2_CARRIER_ROCKET_…`).
    case carrierRocket

    /// The beam of the widow's second form (`MZ2_WIDOW2_BEAMER_…`).
    case widow2Beamer

    /// The beam of the widow's second form, which sweeps (`MZ2_WIDOW2_BEAM_SWEEP_…`).
    case widow2BeamSweep

    /// The flashes, in the order in which id numbers them, from 1.
    ///
    /// - Complexity: O(*n*), where *n* is the number of the weapon's flashes.
    public var flashes: [MonsterFlash] {
        numbers.compactMap(MonsterFlash.init)
    }

    /// The numbers of the flashes.
    fileprivate var numbers: [UInt8] {
        Self.table[self] ?? []
    }

    /// The numbers of each weapon's flashes.
    ///
    /// The two expansions put theirs behind id's.
    private static let table: [MonsterWeapon: [UInt8]] = [
        .tankBlaster: Array(1...3),
        .tankMachineGun: Array(4...22),
        .tankRocket: Array(23...25),
        .infantryMachineGun: Array(26...38),
        .soldierBlaster: [39, 40, 83, 86, 89, 92, 95, 98],
        .soldierShotgun: [41, 42, 84, 87, 90, 93, 96, 99],
        .soldierMachineGun: [43, 44, 85, 88, 91, 94, 97, 100],
        .gunnerMachineGun: Array(45...52),
        .gunnerGrenade: Array(53...56),
        .chickRocket: [57],
        .flyerBlaster: Array(58...59),
        .medicBlaster: [60, 146],
        .gladiatorRailgun: [61],
        .hoverBlaster: [62],
        .actorMachineGun: [63],
        .supertankMachineGun: Array(64...69),
        .supertankRocket: Array(70...72),
        .boss2MachineGunLeft: Array(73...77),
        .boss2Rocket: Array(78...81),
        .floatBlaster: [82],
        .makronBFG: [101],
        .makronBlaster: Array(102...118),
        .makronRailgun: [119],
        .jorgMachineGunLeft: Array(120...125),
        .jorgMachineGunRight: Array(126...131),
        .jorgBFG: [132],
        .boss2MachineGunRight: Array(133...137),
        .carrierMachineGunLeft: [138, 152],
        .carrierMachineGunRight: [139, 153],
        .carrierGrenade: [140],
        .turretMachineGun: [141],
        .turretRocket: [142],
        .turretBlaster: [143],
        .stalkerBlaster: [144],
        .daedalusBlaster: [145],
        .carrierRailgun: [147],
        .widowDisruptor: [148],
        .widowBlaster: [149],
        .widowRail: [150],
        .widowPlasmaBeam: [151],
        .widowRailLeft: [154],
        .widowRailRight: [155],
        .widowBlasterSweep: Array(156...164),
        .widowBlasterTurn: Array(165...182),
        .widowRun: Array(183...190),
        .carrierRocket: Array(191...194),
        .widow2Beamer: Array(195...199),
        .widow2BeamSweep: Array(200...210),
    ]
}
