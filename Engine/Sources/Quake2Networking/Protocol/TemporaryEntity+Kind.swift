// SPDX-License-Identifier: GPL-2.0-or-later
// temp_event_t of id's game/q_shared.h, and what CL_ParseTEnt reads for each.

extension TemporaryEntity {
    /// What a temporary entity is, by id's number (`temp_event_t`).
    ///
    /// ```swift
    /// TemporaryEntity.Kind.bossTeleport.rawValue  // 22
    /// ```
    public enum Kind: UInt8, Sendable, CaseIterable {
        /// A bullet hits a wall (`TE_GUNSHOT`).
        case gunshot = 0

        /// A bullet hits flesh (`TE_BLOOD`).
        case blood = 1

        /// A blaster bolt hits a wall (`TE_BLASTER`).
        case blaster = 2

        /// The trail of the railgun (`TE_RAILTRAIL`).
        case railTrail = 3

        /// A pellet of a shotgun hits a wall (`TE_SHOTGUN`).
        case shotgun = 4

        /// An explosion (`TE_EXPLOSION1`).
        case explosion1 = 5

        /// An explosion like that of a grenade (`TE_EXPLOSION2`).
        case explosion2 = 6

        /// A rocket explodes (`TE_ROCKET_EXPLOSION`).
        case rocketExplosion = 7

        /// A grenade explodes (`TE_GRENADE_EXPLOSION`).
        case grenadeExplosion = 8

        /// Sparks (`TE_SPARKS`).
        case sparks = 9

        /// Something hits water, slime or lava (`TE_SPLASH`).
        case splash = 10

        /// The bubbles of a bullet under water (`TE_BUBBLETRAIL`).
        case bubbleTrail = 11

        /// A shot hits a power screen (`TE_SCREEN_SPARKS`).
        case screenSparks = 12

        /// A shot hits a power shield (`TE_SHIELD_SPARKS`).
        case shieldSparks = 13

        /// A bullet makes sparks (`TE_BULLET_SPARKS`).
        case bulletSparks = 14

        /// A laser makes sparks (`TE_LASER_SPARKS`).
        case laserSparks = 15

        /// The tongue of a parasite (`TE_PARASITE_ATTACK`).
        case parasiteAttack = 16

        /// A rocket explodes under water (`TE_ROCKET_EXPLOSION_WATER`).
        case rocketExplosionInWater = 17

        /// A grenade explodes under water (`TE_GRENADE_EXPLOSION_WATER`).
        case grenadeExplosionInWater = 18

        /// The cable of a medic (`TE_MEDIC_CABLE_ATTACK`).
        case medicCable = 19

        /// A ball of the BFG10K hits someone (`TE_BFG_EXPLOSION`).
        case bfgExplosion = 20

        /// A ball of the BFG10K explodes (`TE_BFG_BIGEXPLOSION`).
        case bfgBigExplosion = 21

        /// A boss teleports. Maps use its number, 22 (`TE_BOSSTPORT`).
        case bossTeleport = 22

        /// A beam from the ball of the BFG10K (`TE_BFG_LASER`).
        case bfgLaser = 23

        /// The cable of the grapple (`TE_GRAPPLE_CABLE`).
        case grappleCable = 24

        /// Sparks and light of welding (`TE_WELDING_SPARKS`).
        case weldingSparks = 25

        /// A shot hits an alien with green blood (`TE_GREENBLOOD`).
        case greenBlood = 26

        /// A shot of the blue hyperblaster hits a wall (`TE_BLUEHYPERBLASTER`).
        case blueHyperblaster = 27

        /// A shot of the Phalanx explodes (`TE_PLASMA_EXPLOSION`).
        case plasmaExplosion = 28

        /// Sparks that fall (`TE_TUNNEL_SPARKS`).
        case tunnelSparks = 29

        /// A green blaster bolt hits a wall (`TE_BLASTER2`).
        case blaster2 = 30

        /// Never sent, and unknown to the client (`TE_RAILTRAIL2`).
        case blueRailTrail = 31

        /// Never sent, and unknown to the client (`TE_FLAME`).
        case flame = 32

        /// Lightning between two entities (`TE_LIGHTNING`).
        case lightning = 33

        /// A line for those who make the game (`TE_DEBUGTRAIL`).
        case debugTrail = 34

        /// An explosion without particles (`TE_PLAIN_EXPLOSION`).
        case plainExplosion = 35

        /// The spot of a flashlight (`TE_FLASHLIGHT`).
        case flashlight = 36

        /// A wall of particles (`TE_FORCEWALL`).
        case forceWall = 37

        /// The plasma beam of a player (`TE_HEATBEAM`).
        case plasmaBeam = 38

        /// The plasma beam of a monster (`TE_MONSTER_HEATBEAM`).
        case monsterPlasmaBeam = 39

        /// Steam, once or for some time (`TE_STEAM`).
        case steam = 40

        /// The bubbles of the plasma beam under water (`TE_BUBBLETRAIL2`).
        case bubbleTrail2 = 41

        /// A lot of blood (`TE_MOREBLOOD`).
        case moreBlood = 42

        /// The plasma beam makes sparks (`TE_HEATBEAM_SPARKS`).
        case plasmaBeamSparks = 43

        /// The plasma beam makes steam (`TE_HEATBEAM_STEAM`).
        case plasmaBeamSteam = 44

        /// The smoke of the chainfist (`TE_CHAINFIST_SMOKE`).
        case chainfistSmoke = 45

        /// A shot hits something electric (`TE_ELECTRIC_SPARKS`).
        case electricSparks = 46

        /// A shot of the disruptor explodes (`TE_TRACKER_EXPLOSION`).
        case trackerExplosion = 47

        /// Something teleports (`TE_TELEPORT_EFFECT`).
        case teleportEffect = 48

        /// A goal in DeathBall (`TE_DBALL_GOAL`).
        case ballGoal = 49

        /// The black widow leaves (`TE_WIDOWBEAMOUT`).
        case widowBeamOut = 50

        /// An antimatter bomb explodes (`TE_NUKEBLAST`).
        case antimatterBlast = 51

        /// The black widow bursts (`TE_WIDOWSPLASH`).
        case widowSplash = 52

        /// A big explosion (`TE_EXPLOSION1_BIG`).
        case bigExplosion = 53

        /// An explosion like ``explosion1`` without particles (`TE_EXPLOSION1_NP`).
        case explosionWithoutParticles = 54

        /// A flechette hits a wall (`TE_FLECHETTE`).
        case flechette = 55

        /// The values that a message of this kind has, in their order.
        ///
        /// It is empty for the two kinds that id's client doesn't know, and which end the connection.
        public var layout: [Value] {
            switch self {
            case .explosion1, .explosion2, .rocketExplosion, .grenadeExplosion, .rocketExplosionInWater,
                .grenadeExplosionInWater, .bfgExplosion, .bfgBigExplosion, .bossTeleport, .plasmaExplosion,
                .plainExplosion, .chainfistSmoke, .trackerExplosion, .teleportEffect, .ballGoal, .antimatterBlast,
                .widowSplash, .bigExplosion, .explosionWithoutParticles:
                [.position]
            case .gunshot, .blood, .blaster, .shotgun, .sparks, .screenSparks, .shieldSparks, .bulletSparks,
                .greenBlood, .blaster2, .moreBlood, .plasmaBeamSparks, .plasmaBeamSteam, .electricSparks, .flechette:
                [.position, .direction]
            case .railTrail, .bubbleTrail, .bfgLaser, .blueHyperblaster, .debugTrail, .bubbleTrail2:
                [.position, .end]
            case .splash, .laserSparks, .weldingSparks, .tunnelSparks:
                [.count, .position, .direction, .color]
            case .parasiteAttack, .medicCable, .plasmaBeam, .monsterPlasmaBeam:
                [.entity, .position, .end]
            case .grappleCable:
                [.entity, .position, .end, .offset]
            case .lightning:
                [.entity, .otherEntity, .position, .end]
            case .flashlight:
                [.position, .entity]
            case .forceWall:
                [.position, .end, .color]
            case .steam:
                [.identifier, .count, .position, .direction, .color, .magnitude, .duration]
            case .widowBeamOut:
                [.identifier, .position]
            case .blueRailTrail, .flame:
                []
            }
        }
    }
}
