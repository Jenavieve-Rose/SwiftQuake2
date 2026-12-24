// SPDX-License-Identifier: GPL-2.0-or-later
// The functions that id's game stores in the fields touch, use and blocked of struct edict_s, and endfunc of
// moveinfo_t.

/// What an entity does when something touches it (`touch`).
///
/// ```swift
/// world[item].touch = .item
/// ```
public enum TouchAction: Sendable, Hashable, Codable {
    /// A platform goes up with a player (`Touch_Plat_Center`).
    case platformTrigger

    /// A spinning thing hurts (`rotating_touch`).
    case rotatingHurt

    /// A button is pushed (`button_touch`).
    case button

    /// A door opens for whoever comes near (`Touch_DoorTrigger`).
    case doorTrigger

    /// A door says why it stays shut (`door_touch`).
    case doorMessage

    /// A trigger goes off (`Touch_Multi`).
    case trigger

    /// Something is blown away (`trigger_push_touch`).
    case push

    /// Something is hurt (`hurt_touch`).
    case hurt

    /// Something gets another weight (`trigger_gravity_touch`).
    case gravity

    /// A monster jumps (`trigger_monsterjump_touch`).
    case monsterJump

    /// An item is picked up (`Touch_Item`).
    case item

    /// An item is picked up, but not by the one who dropped it (`drop_temp_touch`).
    case droppedItem

    /// A lump of meat lands (`gib_touch`).
    case gib

    /// A monster reaches a corner of its path (`path_corner_touch`).
    case pathCorner

    /// A monster reaches the place where it wants to fight (`point_combat_touch`).
    case combatPoint

    /// A heavy object falls on something (`func_object_touch`).
    case objectCrush

    /// An exploding box is pushed (`barrel_touch`).
    case barrelPush

    /// A bomb hits the ground (`misc_viper_bomb_touch`).
    case bombExplode

    /// A player steps into a teleporter (`teleporter_touch`).
    case teleporter

    /// A blaster bolt hurts what it meets (`blaster_touch`).
    case blasterBolt

    /// A grenade goes off on who can be hurt, and bounces off the rest (`Grenade_Touch`).
    case grenade

    /// A rocket goes off (`rocket_touch`).
    case rocket

    /// The ball of the BFG10K goes off (`bfg_touch`).
    case bfg

    /// An actor goes on to its next place (`target_actor_touch`).
    case actorCorner

    /// A mutant that jumps at its enemy (`mutant_jump_touch`).
    case mutantJump

    /// An action that a mission pack brings.
    case added(AddedAction)
}

/// What an entity does when something sets it off (`use`).
///
/// ```swift
/// world[door].use = .door
/// ```
public enum UseAction: Sendable, Hashable, Codable {
    /// A platform becomes an ordinary one (`Use_Plat`).
    case platform

    /// A spinning thing starts or stops (`rotating_use`).
    case rotating

    /// A button is pushed (`button_use`).
    case button

    /// A door opens or closes (`door_use`).
    case door

    /// A train starts or stops (`train_use`).
    case train

    /// An elevator goes to a floor (`trigger_elevator_use`).
    case elevator

    /// A timer starts or stops (`func_timer_use`).
    case timer

    /// A conveyor belt starts or stops (`func_conveyor_use`).
    case conveyor

    /// A secret door opens (`door_secret_use`).
    case secretDoor

    /// Everything inside dies (`use_killbox`).
    case killBox

    /// A trigger goes off (`Use_Multi`).
    case trigger

    /// A trigger can be touched from now on (`trigger_enable`).
    case triggerEnable

    /// A trigger passes on what set it off (`trigger_relay_use`).
    case relay

    /// A lock takes a key (`trigger_key_use`).
    case key

    /// A counter counts (`trigger_counter_use`).
    case counter

    /// A dangerous place is turned on or off (`hurt_use`).
    case hurt

    /// An effect is shown (`Use_Target_Tent`).
    case temporaryEntity

    /// A sound is played (`Use_Target_Speaker`).
    case speaker

    /// The mission text changes (`Use_Target_Help`).
    case help

    /// A secret is found (`use_target_secret`).
    case secret

    /// A goal is reached (`use_target_goal`).
    case goal

    /// An explosion goes off (`use_target_explosion`).
    case explosion

    /// The level ends (`use_target_changelevel`).
    case changeLevel

    /// Sparks or liquid splash (`use_target_splash`).
    case splash

    /// A new entity appears (`use_target_spawner`).
    case spawner

    /// A blaster fires (`use_target_blaster`).
    case blaster

    /// Something is noted for the other maps (`trigger_crosslevel_trigger_use`).
    case crossLevelTrigger

    /// A laser is turned on or off (`target_laser_use`).
    case laser

    /// A light starts to get brighter or darker (`target_lightramp_use`).
    case lightRamp

    /// The ground starts to shake (`target_earthquake_use`).
    case earthquake

    /// A hidden item appears (`Use_Item`).
    case item

    /// The way between two areas opens or closes (`Use_Areaportal`).
    case areaPortal

    /// A light goes on or off (`light_use`).
    case light

    /// A wall appears or disappears (`func_wall_use`).
    case wall

    /// A heavy object appears and falls (`func_object_use`).
    case object

    /// A brush breaks apart (`func_explosive_use`).
    case explosive

    /// A brush that can break apart appears (`func_explosive_spawn`).
    case explosiveSpawn

    /// The black hole closes (`misc_blackhole_use`).
    case blackHole

    /// The commander's body falls over (`commander_body_use`).
    case commanderBody

    /// A ship appears and flies off (`misc_viper_use` and `misc_strogg_ship_use`).
    case ship

    /// A ship drops its bomb (`misc_viper_bomb_use`).
    case bomb

    /// A satellite dish turns (`misc_satellite_dish_use`).
    case satelliteDish

    /// A display shows a text (`target_string_use`).
    case display

    /// A clock starts (`func_clock_use`).
    case clock

    /// A monster gets angry at the player who set it off (`monster_use`).
    case monster

    /// A hidden monster appears (`monster_triggered_spawn_use`).
    case monsterAppear

    /// An actor begins its path (`actor_use`).
    case actor

    /// The Makron that stands out of reach goes away (`Use_Boss3`).
    case bossStand

    /// An action that a mission pack brings.
    case added(AddedAction)
}

/// What a mover does when something is in its way (`blocked`).
///
/// ```swift
/// world[door].blocked = .door
/// ```
public enum BlockedAction: Sendable, Hashable, Codable {
    /// A platform turns back (`plat_blocked`).
    case platform

    /// A spinning thing hurts (`rotating_blocked`).
    case rotating

    /// A door opens or closes again (`door_blocked`).
    case door

    /// A train crushes (`train_blocked`).
    case train

    /// A secret door crushes (`door_secret_blocked`).
    case secretDoor

    /// A turret crushes what is in its way (`turret_blocked`).
    case turret

    /// An action that a mission pack brings.
    case added(AddedAction)
}

/// What a mover does when it arrives (`moveinfo.endfunc`).
///
/// ```swift
/// world[door].mover.ending = .doorAtTop
/// ```
public enum MoveEnding: Sendable, Hashable, Codable {
    /// A platform is up (`plat_hit_top`).
    case platformAtTop

    /// A platform is down (`plat_hit_bottom`).
    case platformAtBottom

    /// A button is pushed in, and sets off its targets (`button_wait`).
    case buttonPressed

    /// A button is out again (`button_done`).
    case buttonReleased

    /// A door is open (`door_hit_top`).
    case doorAtTop

    /// A door is closed (`door_hit_bottom`).
    case doorAtBottom

    /// A train has reached a corner (`train_wait`).
    case trainAtCorner

    /// A secret door has made its first move (`door_secret_move1`).
    case secretDoorAside

    /// A secret door is open (`door_secret_move3`).
    case secretDoorOpen

    /// A secret door is halfway back (`door_secret_move5`).
    case secretDoorHalfway

    /// A secret door is closed (`door_secret_done`).
    case secretDoorClosed

    /// An action that a mission pack brings.
    case added(AddedAction)
}
