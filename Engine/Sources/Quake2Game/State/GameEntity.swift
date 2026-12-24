// SPDX-License-Identifier: GPL-2.0-or-later
// The part of struct edict_s that is private to the game, in id's game/g_local.h.
public import Quake2Foundation
public import Quake2Networking

/// The part of an entity that only the game knows (`edict_s` after the comment "do not modify anything above this").
///
/// The game keeps one for each place under the same number as the server's ``SharedEntity``. Entities refer to each
/// other only by ``EntityReference``, so a reference to something that has left the game leads nowhere.
///
/// ```swift
/// world[crate].movement = .step
/// world[crate].health = 10
/// world[crate].death = .barrel
/// ```
public struct GameEntity: Sendable, Codable {
    // MARK: What it is

    /// The name of its kind, such as `func_door` (`classname`).
    public var className: String?

    /// The names and texts that the map gave it.
    public var keys = MapKeys()

    /// The choices that the map made for it, whose meaning depends on the kind (`spawnflags`).
    public var spawnFlags: Int32 = 0

    /// What it can do and what can't be done to it.
    public var flags: EntityFlags = []

    /// The item that it is, or that a lock needs (`item`).
    public var item: ItemIndex?

    /// When it left the game, in seconds of the level (`freetime`).
    public var freeTime: Float = 0

    // MARK: What it does

    /// What it does at the start of each frame (`prethink`).
    public var preThink: ThinkAction?

    /// What it does when its time comes (`think`).
    public var think: ThinkAction?

    /// When its time comes, in seconds of the level, or 0 for never (`nextthink`).
    public var nextThink: Float = 0

    /// What it does when something is in its way (`blocked`).
    public var blocked: BlockedAction?

    /// What it does when something touches it (`touch`).
    public var touch: TouchAction?

    /// What it does when something sets it off (`use`).
    public var use: UseAction?

    /// What it does when it is hurt (`pain`).
    public var pain: PainAction?

    /// What it does when its health is used up (`die`).
    public var death: DeathAction?

    // MARK: How it moves

    /// How it moves (`movetype`).
    public var movement = MovementKind.none

    /// Its velocity in units a second.
    public var velocity = SIMD3<Float>.zero

    /// How it turns, in degrees a second (`avelocity`).
    public var angularVelocity = SIMD3<Float>.zero

    /// How strongly it is pulled down, where 1 is as usual.
    public var gravity: Float = 0

    /// Its mass.
    public var mass: Int32 = 0

    /// The direction in which it goes, pushes or fires (`movedir`).
    public var moveDirection = SIMD3<Float>.zero

    /// Where the muzzle of a turret is, or its driver's seat (`move_origin`).
    public var muzzleOffset = SIMD3<Float>.zero

    /// Where a turret should aim (`move_angles`).
    public var aimAngles = SIMD3<Float>.zero

    /// The first of its two places (`pos1`).
    public var firstPosition = SIMD3<Float>.zero

    /// The second of its two places (`pos2`).
    public var secondPosition = SIMD3<Float>.zero

    /// The speed that the map gave it.
    public var speed: Float = 0

    /// How much faster it gets (`accel`).
    public var acceleration: Float = 0

    /// How much slower it gets (`decel`).
    public var deceleration: Float = 0

    /// How it moves between two places.
    public var mover = MoverState()

    /// What it stands on (`groundentity`).
    public var ground: EntityReference?

    /// How often ``ground`` had been linked when the entity began to stand on it (`groundentity_linkcount`).
    public var groundLinkCount = 0

    /// The liquid that it is in (`watertype`).
    public var liquid: Contents = []

    /// How deep it is in the liquid, from 0 to 3 (`waterlevel`).
    public var liquidDepth: Int32 = 0

    // MARK: How it is hurt

    /// Its health.
    public var health: Int32 = 0

    /// The most health it has as a rule (`max_health`).
    public var maximumHealth: Int32 = 0

    /// How little health makes it fall to pieces (`gib_health`).
    public var gibHealth: Int32 = 0

    /// Whether hits hurt it (`takedamage`).
    public var vulnerability = Vulnerability.none

    /// Whether it is alive (`deadflag`).
    public var life = LifeState.alive

    /// How much it hurts others (`dmg`).
    public var damage: Int32 = 0

    /// How much its explosion hurts (`radius_dmg`).
    public var radiusDamage: Int32 = 0

    /// How far its explosion reaches (`dmg_radius`).
    public var damageRadius: Float = 0

    // MARK: Other entities

    /// The entity that ``MapKeys/target`` led to (`target_ent`).
    public var targetEntity: EntityReference?

    /// The place to which it is on its way (`goalentity`).
    public var goal: EntityReference?

    /// The corner or enemy for which it is making (`movetarget`).
    public var moveTarget: EntityReference?

    /// What it fights, or what belongs to it (`enemy`).
    public var enemy: EntityReference?

    /// What it fought before (`oldenemy`).
    public var oldEnemy: EntityReference?

    /// Whoever set it off (`activator`).
    public var activator: EntityReference?

    /// The next entity in a passing list, such as the items of a group (`chain`).
    public var chain: EntityReference?

    /// The next part of its team (`teamchain`).
    public var nextInTeam: EntityReference?

    /// The first part of its team (`teammaster`).
    public var teamLeader: EntityReference?

    /// The invisible entity that marks a player's own last noise (`mynoise`).
    public var noiseMark: EntityReference?

    /// The invisible entity that marks where a player's last shot hit (`mynoise2`).
    public var impactMark: EntityReference?

    // MARK: Time

    /// When it was last put to another place (`teleport_time`).
    public var teleportTime: Float = 0

    /// When something about it began or ends (`timestamp`).
    public var timestamp: Float = 0

    /// Whom a place that hurts has hurt since it last went off, or `nil` for everything else.
    public var lastPulse: HurtPulse?

    /// The seconds between two times it goes off (`wait`).
    public var wait: Float = 0

    /// The seconds before its targets go off (`delay`).
    public var delay: Float = 0

    /// By how many seconds ``wait`` varies (`random`).
    public var randomWait: Float = 0

    /// When it can be touched again (`touch_debounce_time`).
    public var nextTouch: Float = 0

    /// When it can feel pain again (`pain_debounce_time`).
    public var nextPain: Float = 0

    /// When a liquid can hurt it again (`damage_debounce_time`).
    public var nextLiquidDamage: Float = 0

    /// When the wind can be heard again (`fly_sound_debounce_time`).
    public var nextWindSound: Float = 0

    /// When it last moved or was heard (`last_move_time`).
    public var lastMoveTime: Float = 0

    /// When it runs out of air (`air_finished`).
    public var airEnd: Float = 0

    /// Until when its power armour glows (`powerarmor_time`).
    public var powerArmorGlowEnd: Float = 0

    // MARK: Numbers whose meaning depends on the kind

    /// A number of the map, such as how much ammunition there is (`count`).
    public var count: Int32 = 0

    /// Which of its sounds the map chose (`sounds`).
    public var soundSet: Int32 = 0

    /// Which look, light or door the map chose (`style`).
    public var style: Int32 = 0

    /// Its sound (`noise_index`).
    public var noise = SoundIndex.none

    /// How loud its sound is (`volume`).
    public var volume: Float = 0

    /// How fast its sound fades with the distance (`attenuation`).
    public var attenuation: Float = 0

    // MARK: Monsters and players

    /// How high its eyes are above its origin (`viewheight`).
    public var viewHeight: Int32 = 0

    /// How fast it turns, in degrees for each frame (`yaw_speed`).
    public var yawSpeed: Float = 0

    /// The direction in which it wants to look (`ideal_yaw`).
    public var idealYaw: Float = 0

    /// How well a player can be seen (`light_level`).
    public var lightLevel: Int32 = 0

    /// What a monster remembers.
    public var monster = MonsterState()

    /// Creates an empty place.
    public init() {}
}
