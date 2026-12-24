// SPDX-License-Identifier: GPL-2.0-or-later
// The functions that id's game stores in the fields think and prethink of struct edict_s.

/// What an entity does when its time comes (`think`).
///
/// ```swift
/// world[door].think = .doorGoDown
/// world[door].nextThink = world.level.time(after: 3)
/// ```
public enum ThinkAction: Sendable, Hashable, Codable {
    /// It leaves the game (`G_FreeEdict`).
    case free

    /// It sets off its targets, which had to wait (`Think_Delay`).
    case fireDelayedTargets

    /// It sinks to the floor, as things that can be pushed do (`M_droptofloor`).
    case settleOnFloor

    /// A grenade goes off (`Grenade_Explode`).
    case grenadeExplode

    /// The flying ball of the BFG10K burns those nearby (`bfg_think`).
    case bfgBurn

    /// The BFG10K flashes where its ball has hit (`bfg_explode`).
    case bfgFlash

    /// An action that a mission pack brings.
    case added(AddedAction)

    // MARK: Monsters

    /// A monster does what it does in a frame (`monster_think`).
    case monster

    /// A monster begins what its map wants of it (`walkmonster_start_go` and its likes).
    case monsterStart(MonsterMotion)

    /// A hidden monster appears (`monster_triggered_spawn`).
    case monsterAppear

    /// Flies come to a dead monster (`M_FliesOn`).
    case fliesArrive

    /// The flies leave it (`M_FliesOff`).
    case fliesLeave

    /// The driver of a turret finds it (`turret_driver_link`).
    case driverStart

    /// The driver of a turret aims it (`turret_driver_think`).
    case driver

    /// A big monster explodes piece by piece (`BossExplode`).
    case bossExplode

    /// A shot down icarus falls until it explodes (`hover_deadthink`).
    case icarusFall

    /// The empty body of the Makron twitches (`makron_torso_think`).
    case makronTorso

    /// The Makron leaves Jorg (`MakronSpawn`).
    case makronAppear

    /// The Makron stands where the player can't reach him (`Think_Boss3Stand`).
    case bossStand

    // MARK: Movers

    /// It starts on a straight way (`Move_Begin`).
    case moveBegin

    /// It covers the last part of a straight way (`Move_Final`).
    case moveFinal

    /// It has arrived (`Move_Done`).
    case moveDone

    /// It changes its speed on the way (`Think_AccelMove`).
    case moveAccelerating

    /// It starts to turn (`AngleMove_Begin`).
    case turnBegin

    /// It covers the last part of a turn (`AngleMove_Final`).
    case turnFinal

    /// It has turned far enough (`AngleMove_Done`).
    case turnDone

    /// A platform goes down (`plat_go_down`).
    case platformGoDown

    /// A button comes out again (`button_return`).
    case buttonReturn

    /// A door closes (`door_go_down`).
    case doorGoDown

    /// The parts of a door agree on their speeds (`Think_CalcMoveSpeed`).
    case doorMatchSpeeds

    /// A door puts a trigger around itself (`Think_SpawnDoorTrigger`).
    case doorSpawnTrigger

    /// A train finds the corner at which it starts (`func_train_find`).
    case trainFind

    /// A train sets off for the next corner (`train_next`).
    case trainNext

    /// An elevator's trigger finds its train (`trigger_elevator_init`).
    case elevatorFind

    /// A timer goes off (`func_timer_think`).
    case timerFire

    /// A secret door slides aside after its first move (`door_secret_move2`).
    case secretDoorSlide

    /// A secret door starts back (`door_secret_move4`).
    case secretDoorReturn

    /// A secret door takes its first place again (`door_secret_move6`).
    case secretDoorClose

    // MARK: Triggers and targets

    /// A trigger is ready again (`multi_wait`).
    case triggerReady

    /// An explosion goes off after its delay (`target_explosion_explode`).
    case explosionExplode

    /// It checks what was set off on other maps (`target_crosslevel_target_think`).
    case crossLevelCheck

    /// A laser is set up once everything else is there (`target_laser_start`).
    case laserStart

    /// A laser burns what it hits (`target_laser_think`).
    case laserFire

    /// A light gets brighter or darker (`target_lightramp_think`).
    case lightRamp

    /// The ground shakes (`target_earthquake_think`).
    case earthquake

    // MARK: Items

    /// An item falls to the floor below it (`droptofloor`).
    case itemDropToFloor

    /// An item is back (`DoRespawn`).
    case itemRespawn

    /// A dropped item can be picked up, by the one who dropped it too (`drop_make_touchable`).
    case itemMakeTouchable

    /// The health above the usual wears off (`MegaHealth_think`).
    case megaHealth

    // MARK: Miscellany

    /// A lump of meat lies down (`gib_think`).
    case gibSettle

    /// The model of the test level moves (`TH_viewthing`).
    case viewThing

    /// A heavy object begins to fall (`func_object_release`).
    case objectRelease

    /// An exploding box goes off (`barrel_explode`).
    case barrelExplode

    /// A picture sequence starts again when it is over.
    case animate(AnimationLoop)

    /// The commander's body falls over (`commander_body_think`).
    case commanderBodyFall

    /// The commander's body lies on the floor (`commander_body_drop`).
    case commanderBodyDrop

    /// A satellite dish turns (`misc_satellite_dish_think`).
    case satelliteDishTurn

    /// A clock counts (`func_clock_think`).
    case clockCount

    /// A falling bomb points along its way (`misc_viper_bomb_prethink`).
    case bombTilt

    /// A turret finds its muzzle and begins to aim (`turret_breach_finish_init`).
    case turretStart

    /// A turret turns to where it should aim (`turret_breach_think`).
    case turretAim

    /// A start place takes the name of the one beside it (`SP_FixCoopSpots`).
    case nameStart

    /// A map without start places for several players gets some (`SP_CreateCoopSpots`).
    case addStarts
}

/// A sequence of pictures that scenery shows for ever.
///
/// ```swift
/// world[tank].think = .animate(.easterTank)
/// ```
public enum AnimationLoop: Sendable, Hashable, Codable {
    /// The black hole (`misc_blackhole_think`).
    case blackHole

    /// The tank of the hidden show (`misc_eastertank_think`).
    case easterTank

    /// The first dancer of the hidden show (`misc_easterchick_think`).
    case easterChick

    /// The second dancer of the hidden show (`misc_easterchick2_think`).
    case secondEasterChick

    /// A flag in the wind (`misc_banner_think`).
    case banner

    /// The pictures it goes through, over and over.
    var frames: Range<UInt16> {
        switch self {
        case .blackHole: 0..<19
        case .easterTank: 254..<293
        case .easterChick: 208..<247
        case .secondEasterChick: 248..<287
        case .banner: 0..<16
        }
    }
}

/// An action that a mission pack adds to those of the base game.
///
/// The pack numbers its own actions. The base game only keeps the number, and hands it back when it is time.
///
/// ```swift
/// world[turret].think = .added(AddedAction(3))
/// ```
public struct AddedAction: Sendable, Hashable, Codable {
    /// The pack's number for the action.
    public let number: UInt16

    /// Creates an action.
    ///
    /// - Parameter number: The pack's number for it.
    public init(_ number: UInt16) {
        self.number = number
    }
}
