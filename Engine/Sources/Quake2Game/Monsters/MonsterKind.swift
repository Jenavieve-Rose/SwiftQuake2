// SPDX-License-Identifier: GPL-2.0-or-later
// The monsters of id's game, each a file m_*.c.
public import Quake2Networking

/// Which monster an entity is.
///
/// The three guards are one kind, whose skin tells them apart, and so are the two tanks.
///
/// ```swift
/// world[number].monster.kind = .berserk
/// ```
public enum MonsterKind: Sendable, Hashable, Codable {
    /// An actor of the old test maps (`m_actor.c`).
    case actor

    /// A berserker (`m_berserk.c`).
    case berserk

    /// A hornet (`m_boss2.c`).
    case hornet

    /// A brain (`m_brain.c`).
    case brain

    /// An iron maiden (`m_chick.c`).
    case ironMaiden

    /// A barracuda shark (`m_flipper.c`).
    case shark

    /// A technician (`m_float.c`).
    case technician

    /// A flyer (`m_flyer.c`).
    case flyer

    /// A gladiator (`m_gladiator.c`).
    case gladiator

    /// A gunner (`m_gunner.c`).
    case gunner

    /// An icarus (`m_hover.c`).
    case icarus

    /// An infantry (`m_infantry.c`).
    case infantry

    /// A prisoner (`m_insane.c`).
    case prisoner

    /// Jorg (`m_boss31.c`).
    case jorg

    /// The Makron (`m_boss32.c`).
    case makron

    /// A medic (`m_medic.c`).
    case medic

    /// A mutant (`m_mutant.c`).
    case mutant

    /// A parasite (`m_parasite.c`).
    case parasite

    /// A light guard, a shotgun guard or a machine gun guard (`m_soldier.c`).
    case soldier

    /// A supertank (`m_supertank.c`).
    case supertank

    /// A tank or a tank commander (`m_tank.c`).
    case tank

    /// The driver of a turret (`g_turret.c`).
    case turretDriver

    /// A monster that a mission pack brings.
    case added(AddedAction)

    /// Every kind of the base game.
    static let baseKinds: [MonsterKind] = [
        .actor, .berserk, .hornet, .brain, .ironMaiden, .shark, .technician, .flyer, .gladiator, .gunner, .icarus,
        .infantry, .prisoner, .jorg, .makron, .medic, .mutant, .parasite, .soldier, .supertank, .tank,
        .turretDriver,
    ]
}

extension GameWorld {
    /// Returns how a monster behaves.
    ///
    /// - Parameter number: The monster.
    /// - Returns: The type with its functions, or `nil` if the entity isn't a monster.
    public func monster(_ number: EntityNumber) -> (any Monster.Type)? {
        self[number].monster.kind.flatMap(behavior(of:))
    }

    /// Returns how a kind of monster behaves.
    ///
    /// - Parameter kind: The kind.
    /// - Returns: The type with its functions, or `nil` if the mission pack doesn't know the kind.
    func behavior(of kind: MonsterKind) -> (any Monster.Type)? {
        switch kind {
        case .actor: StageActor.self
        case .berserk: Berserk.self
        case .hornet: Hornet.self
        case .brain: Brain.self
        case .ironMaiden: IronMaiden.self
        case .shark: Shark.self
        case .technician: Technician.self
        case .flyer: Flyer.self
        case .gladiator: Gladiator.self
        case .gunner: Gunner.self
        case .icarus: Icarus.self
        case .infantry: Infantry.self
        case .prisoner: Prisoner.self
        case .jorg: Jorg.self
        case .makron: Makron.self
        case .medic: Medic.self
        case .mutant: Mutant.self
        case .parasite: Parasite.self
        case .soldier: Soldier.self
        case .supertank: Supertank.self
        case .tank: Tank.self
        case .turretDriver: TurretDriver.self
        case .added(let action): rules.monster(action)
        }
    }
}
