// SPDX-License-Identifier: GPL-2.0-or-later
// client_persistant_t, client_respawn_t and gclient_s of id's game/g_local.h.
public import Quake2Collision
public import Quake2Foundation

/// What the game keeps of a player besides the entity (`gclient_s`).
///
/// ``belongings`` last from map to map, ``visit`` lasts until the player leaves the map, and everything else begins
/// anew whenever the player comes back to life.
///
/// ```swift
/// world[player: number]?.belongings.powerCubes |= 1
/// ```
public struct PlayerRecord: Sendable, Codable {
    /// What the player carries, which lasts from map to map (`pers`).
    public var belongings = Belongings()

    /// What the game knows of the player's time on this map (`resp`).
    public var visit = PlayerVisit()

    /// Where the player's last move ended, by which the game sees that something else has moved the player since
    /// (`old_pmove`).
    public var lastMovement = MovementState()

    // MARK: Keys

    /// The keys that are down (`buttons`).
    public var buttons: PlayerButtons = []

    /// The keys that were down before the last command (`oldbuttons`).
    public var oldButtons: PlayerButtons = []

    /// The keys that went down since the last frame (`latched_buttons`).
    public var latchedButtons: PlayerButtons = []

    // MARK: Weapon, view and body

    /// The weapon in the player's hands.
    public var weaponry = PlayerWeaponry()

    /// What shakes and colours the view.
    public var view = PlayerViewState()

    /// The animation of the player's body.
    public var animation = PlayerAnimation()

    /// What covers the player's screen.
    public var panels: PlayerPanels = []

    /// The direction in which the player aims (`v_angle`).
    public var viewAngles = SIMD3<Float>.zero

    /// The velocity of the last frame, from which a fall is told (`oldvelocity`).
    public var oldVelocity = SIMD3<Float>.zero

    /// The direction in which a dead player looks: at the killer (`killer_yaw`).
    public var killerYaw: Float = 0

    // MARK: Water

    /// When a player without air is hurt again (`next_drown_time`).
    public var nextDrownTime: Float = 0

    /// How deep in a liquid the player was in the frame before (`old_waterlevel`).
    public var oldLiquidDepth: Int32 = 0

    /// Whether the next breath through the rebreather sounds like the second one (`breather_sound`).
    public var breathesOut = false

    // MARK: Items

    /// How brightly the screen flashes after a pick-up (`bonus_alpha`).
    public var pickUpFlash: Float = 0

    /// Until when the picked up item is shown (`pickup_msg_time`).
    public var pickUpMessageEnd: Float = 0

    /// The frame in which the quadruple damage ends (`quad_framenum`).
    public var quadEnd: Float = 0

    /// The frame in which the invulnerability ends (`invincible_framenum`).
    public var invulnerabilityEnd: Float = 0

    /// The frame in which the rebreather is used up (`breather_framenum`).
    public var breatherEnd: Float = 0

    /// The frame in which the environment suit is used up (`enviro_framenum`).
    public var environmentSuitEnd: Float = 0

    // MARK: Hits, talk and watching

    /// What hits have done to the player in this frame.
    public var harm = FrameHarm()

    /// When the player spoke.
    public var chat = ChatHistory()

    /// From when on a dead player can come back (`respawn_time`).
    public var respawnTime: Float = 0

    /// The player whom a spectator follows (`chase_target`).
    public var chaseTarget: EntityReference?

    /// Whether a spectator's text about the followed player must be sent again (`update_chase`).
    public var needsChaseUpdate = false

    /// Creates the record of a player who has just come.
    public init() {}

    /// How the player looks to others, as `model/skin`.
    ///
    /// - Complexity: O(*n*), where *n* is the length of the player's settings.
    public var skin: String {
        belongings.userInfo["skin"] ?? ""
    }
}

/// What the game knows of a player's time on one map (`client_respawn_t`).
///
/// ```swift
/// world[player: number]?.visit.score += 1
/// ```
public struct PlayerVisit: Sendable, Codable {
    /// What a player of a co-operative game carries after coming back to life (`coop_respawn`).
    public var respawnBelongings = Belongings()

    /// The frame in which the player came (`enterframe`).
    public var enterFrame: Int32 = 0

    /// The player's frags, or the points of a co-operative game (`score`).
    public var score: Int32 = 0

    /// The view angles of the player's last command (`cmd_angles`).
    public var commandAngles = SIMD3<Float>.zero

    /// Whether the player only watches at the moment (`spectator`).
    ///
    /// ``Belongings/wantsToWatch`` says what the player wants; the game follows after a while.
    public var isSpectator = false

    /// Creates the visit of a player who has just come.
    public init() {}
}

/// What a player carries from map to map (`client_persistant_t`).
///
/// ```swift
/// world[player: number]?.belongings.limits.shells = 150
/// ```
public struct Belongings: Sendable, Codable {
    /// The player's settings, as the player's machine sent them (`userinfo`).
    public var userInfo = InfoString()

    /// The player's name, at most 15 characters of it (`netname`).
    public var name = ""

    /// Which hand holds the weapon (`hand`).
    public var hand = Handedness.right

    /// Whether the player's machine is connected, which it isn't yet after a game was loaded (`connected`).
    public var isConnected = false

    /// Whether the player wants to watch only (`spectator`).
    public var wantsToWatch = false

    /// The health, between two maps (`health`).
    public var savedHealth: Int32 = 0

    /// What cheats and the power armour do, between two maps (`savedFlags`).
    public var savedFlags: EntityFlags = []

    /// The points of a co-operative game, between two maps (`score`).
    public var savedScore: Int32 = 0

    /// How many changes of the mission's texts the player has been told of (`game_helpchanged`).
    public var toldObjectiveChanges: Int32 = 0

    /// For how many frames the sign for new mission texts has blinked, or 0 if the player has read them
    /// (`helpchanged`).
    public var objectiveBlinks: Int32 = 0

    /// How many of each item the player has, by ``ItemIndex`` (`inventory`).
    public var inventory = [Int32](repeating: 0, count: 256)

    /// The item that the player has chosen in the list (`selected_item`).
    public var selectedItem: ItemIndex?

    /// The weapon in the player's hands.
    public var weapon: ItemIndex?

    /// The weapon before that one (`lastweapon`).
    public var lastWeapon: ItemIndex?

    /// How much ammunition the player can carry.
    public var limits = AmmunitionLimits()

    /// The power cubes that a player of a co-operative game has, a bit for each (`power_cubes`).
    public var powerCubes: Int32 = 0

    /// The most health that the player has as a rule (`max_health`).
    public var maximumHealth: Int32 = 0

    /// Creates the belongings of a player who has nothing.
    public init() {}

    /// Accesses how many of an item the player has.
    ///
    /// - Parameter item: The item.
    public subscript(item: ItemIndex) -> Int32 {
        get { inventory[Int(item.rawValue)] }
        set { inventory[Int(item.rawValue)] = newValue }
    }
}
