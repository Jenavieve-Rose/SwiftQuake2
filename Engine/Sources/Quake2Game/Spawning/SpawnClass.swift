// SPDX-License-Identifier: GPL-2.0-or-later
// spawns of id's game/g_spawn.c.

/// The kinds of entity that maps place, besides the items (`spawns`).
///
/// ```swift
/// let isMonster = SpawnClass(rawValue: "monster_medic")?.isMonster  // true
/// ```
public enum SpawnClass: String, Sendable, CaseIterable {
    /// Some health (`SP_item_health`).
    case itemHealth = "item_health"

    /// A small piece of health (`SP_item_health_small`).
    case itemHealthSmall = "item_health_small"

    /// Much health (`SP_item_health_large`).
    case itemHealthLarge = "item_health_large"

    /// Health above the usual limit (`SP_item_health_mega`).
    case itemHealthMega = "item_health_mega"

    /// Where a player begins (`SP_info_player_start`).
    case infoPlayerStart = "info_player_start"

    /// Where a player of a deathmatch begins (`SP_info_player_deathmatch`).
    case infoPlayerDeathmatch = "info_player_deathmatch"

    /// Where a player of a co-operative game begins (`SP_info_player_coop`).
    case infoPlayerCoop = "info_player_coop"

    /// From where the players look at the level when it is over (`SP_info_player_intermission`).
    case infoPlayerIntermission = "info_player_intermission"

    /// A platform (`SP_func_plat`).
    case funcPlat = "func_plat"

    /// A button (`SP_func_button`).
    case funcButton = "func_button"

    /// A door that slides (`SP_func_door`).
    case funcDoor = "func_door"

    /// A secret door (`SP_func_door_secret`).
    case funcDoorSecret = "func_door_secret"

    /// A door that turns (`SP_func_door_rotating`).
    case funcDoorRotating = "func_door_rotating"

    /// A brush model that turns all the time (`SP_func_rotating`).
    case funcRotating = "func_rotating"

    /// A train (`SP_func_train`).
    case funcTrain = "func_train"

    /// Water that rises and sinks (`SP_func_water`).
    case funcWater = "func_water"

    /// A conveyor belt (`SP_func_conveyor`).
    case funcConveyor = "func_conveyor"

    /// What parts two areas of the map (`SP_func_areaportal`).
    case funcAreaportal = "func_areaportal"

    /// A clock (`SP_func_clock`).
    case funcClock = "func_clock"

    /// A wall that can appear and go away (`SP_func_wall`).
    case funcWall = "func_wall"

    /// A brush model that falls (`SP_func_object`).
    case funcObject = "func_object"

    /// A timer (`SP_func_timer`).
    case funcTimer = "func_timer"

    /// A brush model that breaks (`SP_func_explosive`).
    case funcExplosive = "func_explosive"

    /// A place in which everything dies (`SP_func_killbox`).
    case funcKillbox = "func_killbox"

    /// A trigger that goes off when the level begins (`SP_trigger_always`).
    case triggerAlways = "trigger_always"

    /// A trigger that goes off once (`SP_trigger_once`).
    case triggerOnce = "trigger_once"

    /// A trigger that goes off again and again (`SP_trigger_multiple`).
    case triggerMultiple = "trigger_multiple"

    /// A trigger that passes on what sets it off (`SP_trigger_relay`).
    case triggerRelay = "trigger_relay"

    /// A place that blows players away (`SP_trigger_push`).
    case triggerPush = "trigger_push"

    /// A place that hurts (`SP_trigger_hurt`).
    case triggerHurt = "trigger_hurt"

    /// A trigger that needs a key (`SP_trigger_key`).
    case triggerKey = "trigger_key"

    /// A trigger that counts (`SP_trigger_counter`).
    case triggerCounter = "trigger_counter"

    /// What sends a train to a floor (`SP_trigger_elevator`).
    case triggerElevator = "trigger_elevator"

    /// A place with its own gravity (`SP_trigger_gravity`).
    case triggerGravity = "trigger_gravity"

    /// A place in which monsters jump (`SP_trigger_monsterjump`).
    case triggerMonsterjump = "trigger_monsterjump"

    /// An effect (`SP_target_temp_entity`).
    case targetTempEntity = "target_temp_entity"

    /// A sound (`SP_target_speaker`).
    case targetSpeaker = "target_speaker"

    /// An explosion (`SP_target_explosion`).
    case targetExplosion = "target_explosion"

    /// An exit to another level (`SP_target_changelevel`).
    case targetChangelevel = "target_changelevel"

    /// A secret (`SP_target_secret`).
    case targetSecret = "target_secret"

    /// A goal (`SP_target_goal`).
    case targetGoal = "target_goal"

    /// A splash (`SP_target_splash`).
    case targetSplash = "target_splash"

    /// What makes other entities (`SP_target_spawner`).
    case targetSpawner = "target_spawner"

    /// What fires blaster bolts (`SP_target_blaster`).
    case targetBlaster = "target_blaster"

    /// What other levels remember (`SP_target_crosslevel_trigger`).
    case targetCrosslevelTrigger = "target_crosslevel_trigger"

    /// What goes off by what happened in other levels (`SP_target_crosslevel_target`).
    case targetCrosslevelTarget = "target_crosslevel_target"

    /// A laser (`SP_target_laser`).
    case targetLaser = "target_laser"

    /// What changes the objectives (`SP_target_help`).
    case targetHelp = "target_help"

    /// A corner of the path of an actor (`SP_target_actor`).
    case targetActor = "target_actor"

    /// What changes a light slowly (`SP_target_lightramp`).
    case targetLightramp = "target_lightramp"

    /// An earthquake (`SP_target_earthquake`).
    case targetEarthquake = "target_earthquake"

    /// A character of a display (`SP_target_character`).
    case targetCharacter = "target_character"

    /// A display (`SP_target_string`).
    case targetString = "target_string"

    /// The map itself (`SP_worldspawn`).
    case worldspawn

    /// A model for the artists (`SP_viewthing`).
    case viewthing

    /// A light (`SP_light`).
    case light

    /// A lamp of the mines (`SP_light_mine1`).
    case lightMine1 = "light_mine1"

    /// Another lamp of the mines (`SP_light_mine2`).
    case lightMine2 = "light_mine2"

    /// A place that only the light program uses (`SP_info_null`).
    case infoNull = "info_null"

    /// A group that only the map editor uses (`SP_info_null`).
    case funcGroup = "func_group"

    /// A place that others aim at (`SP_info_notnull`).
    case infoNotnull = "info_notnull"

    /// A corner of a path (`SP_path_corner`).
    case pathCorner = "path_corner"

    /// A place where a monster should fight (`SP_point_combat`).
    case pointCombat = "point_combat"

    /// A barrel that explodes (`SP_misc_explobox`).
    case miscExplobox = "misc_explobox"

    /// A banner (`SP_misc_banner`).
    case miscBanner = "misc_banner"

    /// A satellite dish (`SP_misc_satellite_dish`).
    case miscSatelliteDish = "misc_satellite_dish"

    /// An actor (`SP_misc_actor`).
    case miscActor = "misc_actor"

    /// A torn arm (`SP_misc_gib_arm`).
    case miscGibArm = "misc_gib_arm"

    /// A torn leg (`SP_misc_gib_leg`).
    case miscGibLeg = "misc_gib_leg"

    /// A torn head (`SP_misc_gib_head`).
    case miscGibHead = "misc_gib_head"

    /// A marine who has gone mad (`SP_misc_insane`).
    case miscInsane = "misc_insane"

    /// A dead marine (`SP_misc_deadsoldier`).
    case miscDeadsoldier = "misc_deadsoldier"

    /// A ship that flies (`SP_misc_viper`).
    case miscViper = "misc_viper"

    /// The bomb of a ship (`SP_misc_viper_bomb`).
    case miscViperBomb = "misc_viper_bomb"

    /// A big ship that stands (`SP_misc_bigviper`).
    case miscBigviper = "misc_bigviper"

    /// A ship of the Strogg (`SP_misc_strogg_ship`).
    case miscStroggShip = "misc_strogg_ship"

    /// A teleporter (`SP_misc_teleporter`).
    case miscTeleporter = "misc_teleporter"

    /// Where a teleporter leads (`SP_misc_teleporter_dest`).
    case miscTeleporterDest = "misc_teleporter_dest"

    /// A black hole (`SP_misc_blackhole`).
    case miscBlackhole = "misc_blackhole"

    /// A hidden tank (`SP_misc_eastertank`).
    case miscEastertank = "misc_eastertank"

    /// A hidden Iron Maiden (`SP_misc_easterchick`).
    case miscEasterchick = "misc_easterchick"

    /// Another hidden Iron Maiden (`SP_misc_easterchick2`).
    case miscEasterchick2 = "misc_easterchick2"

    /// A Berserker (`SP_monster_berserk`).
    case monsterBerserk = "monster_berserk"

    /// A Gladiator (`SP_monster_gladiator`).
    case monsterGladiator = "monster_gladiator"

    /// A Gunner (`SP_monster_gunner`).
    case monsterGunner = "monster_gunner"

    /// An Enforcer (`SP_monster_infantry`).
    case monsterInfantry = "monster_infantry"

    /// A Light Guard (`SP_monster_soldier_light`).
    case monsterSoldierLight = "monster_soldier_light"

    /// A Shotgun Guard (`SP_monster_soldier`).
    case monsterSoldier = "monster_soldier"

    /// A Machine Gun Guard (`SP_monster_soldier_ss`).
    case monsterSoldierSs = "monster_soldier_ss"

    /// A Tank (`SP_monster_tank`).
    case monsterTank = "monster_tank"

    /// A Tank Commander (`SP_monster_tank`).
    case monsterTankCommander = "monster_tank_commander"

    /// A Medic (`SP_monster_medic`).
    case monsterMedic = "monster_medic"

    /// A Barracuda Shark (`SP_monster_flipper`).
    case monsterFlipper = "monster_flipper"

    /// An Iron Maiden (`SP_monster_chick`).
    case monsterChick = "monster_chick"

    /// A Parasite (`SP_monster_parasite`).
    case monsterParasite = "monster_parasite"

    /// A Flyer (`SP_monster_flyer`).
    case monsterFlyer = "monster_flyer"

    /// A Brain (`SP_monster_brain`).
    case monsterBrain = "monster_brain"

    /// A Technician (`SP_monster_floater`).
    case monsterFloater = "monster_floater"

    /// An Icarus (`SP_monster_hover`).
    case monsterHover = "monster_hover"

    /// A Mutant (`SP_monster_mutant`).
    case monsterMutant = "monster_mutant"

    /// A Supertank (`SP_monster_supertank`).
    case monsterSupertank = "monster_supertank"

    /// A Hornet (`SP_monster_boss2`).
    case monsterBoss2 = "monster_boss2"

    /// The Makron at rest (`SP_monster_boss3_stand`).
    case monsterBoss3Stand = "monster_boss3_stand"

    /// Jorg (`SP_monster_jorg`).
    case monsterJorg = "monster_jorg"

    /// The body of the Tank Commander (`SP_monster_commander_body`).
    case monsterCommanderBody = "monster_commander_body"

    /// The gun of a turret (`SP_turret_breach`).
    case turretBreach = "turret_breach"

    /// The lower part of a turret (`SP_turret_base`).
    case turretBase = "turret_base"

    /// The driver of a turret (`SP_turret_driver`).
    case turretDriver = "turret_driver"

    /// Whether it is a monster, an actor or a turret's driver, which come with Phase 9.
    public var isMonster: Bool {
        switch self {
        case .monsterCommanderBody: false
        case .miscActor, .miscInsane, .turretDriver: true
        default: rawValue.hasPrefix("monster_")
        }
    }
}
