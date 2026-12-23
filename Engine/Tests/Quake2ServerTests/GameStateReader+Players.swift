// SPDX-License-Identifier: GPL-2.0-or-later
// reference_player_state of the reference's game_state.c.
import Quake2Collision
import Quake2Foundation
import Quake2Game
import Quake2Networking

@testable import Quake2Server

/// What only a game with real players changes, in the order in which the reference gives it.
extension GameStateReader {
    /// Adds all that the game keeps of a player and the other functions leave out.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - state: What the player's machine knows.
    ///   - teleportTime: When the player last came through a teleporter.
    ///   - engine: The engine with the entities.
    mutating func readRest(
        of player: PlayerRecord, _ state: PlayerState, at teleportTime: Float, in engine: ServerEngine
    ) {
        add("teleport_time", teleportTime)
        read(player.belongings)
        readVisit(player.visit)
        readView(of: player)
        readWeapon(of: player)
        readScreen(state)
        add("chase_target", player.chaseTarget, in: engine)
        add("flood_locktill", player.chat.silencedUntil)
        for time in player.chat.times { add("flood_when", time) }
        add("flood_whenhead", player.chat.head)
    }

    /// Adds what a player keeps from level to level (`tell_belongings`).
    ///
    /// - Parameter belongings: What the player keeps.
    private mutating func read(_ belongings: Belongings) {
        add("userinfo", belongings.userInfo.text)
        add("netname", belongings.name)
        add("hand", belongings.hand.rawValue)
        add("connected", belongings.isConnected ? 1 : 0)
        add("pers.health", belongings.savedHealth)
        add("pers.max_health", belongings.maximumHealth)
        add("savedFlags", Int32(bitPattern: belongings.savedFlags.rawValue))
        add("weapon", Int(belongings.weapon?.rawValue ?? 0))
        add("lastweapon", Int(belongings.lastWeapon?.rawValue ?? 0))
        add("pers.score", belongings.savedScore)
        add("game_helpchanged", belongings.toldObjectiveChanges)
        add("pers.helpchanged", belongings.objectiveBlinks)
        add("pers.spectator", belongings.wantsToWatch ? 1 : 0)
    }

    /// Adds what a player keeps from life to life (`tell_visit`).
    ///
    /// - Parameter visit: What the player keeps.
    private mutating func readVisit(_ visit: PlayerVisit) {
        read(visit.respawnBelongings)
        for count in visit.respawnBelongings.inventory { add("coop.inventory", count) }
        add("enterframe", visit.enterFrame)
        add("resp.score", visit.score)
        add("cmd_angles", visit.commandAngles)
        add("resp.spectator", visit.isSpectator ? 1 : 0)
    }

    /// Adds what a player's view and movements are made from (`tell_view`).
    ///
    /// - Parameter player: The player.
    private mutating func readView(of player: PlayerRecord) {
        add("killer_yaw", player.killerYaw)
        add("client.kick_angles", player.view.kickAngles)
        add("client.kick_origin", player.view.kickOrigin)
        add("v_dmg_roll", player.view.damageRoll)
        add("v_dmg_pitch", player.view.damagePitch)
        add("v_dmg_time", player.view.damageEnd)
        add("fall_time", player.view.fallEnd)
        add("fall_value", player.view.fallDepth)
        add("damage_alpha", player.view.damageAlpha)
        add("damage_blend", player.view.damageColor)
        add("bobtime", player.view.bobTime)
        add("oldviewangles", player.view.oldAngles)
        add("next_drown_time", player.nextDrownTime)
        add("old_waterlevel", player.oldLiquidDepth)
        add("breather_sound", player.breathesOut ? 1 : 0)
        add("anim_end", player.animation.end)
        add("anim_priority", player.animation.priority.rawValue)
        add("anim_duck", player.animation.isDucking ? 1 : 0)
        add("anim_run", player.animation.isRunning ? 1 : 0)
    }

    /// Adds a player's panels, keys and weapon (`tell_weapon`).
    ///
    /// - Parameter player: The player.
    private mutating func readWeapon(of player: PlayerRecord) {
        add("showscores", player.panels.contains(.scores) ? 1 : 0)
        add("showinventory", player.panels.contains(.inventory) ? 1 : 0)
        add("showhelp", player.panels.contains(.help) ? 1 : 0)
        add("ammo_index", Int(player.weaponry.ammunition?.rawValue ?? 0))
        add("buttons", Int(player.buttons.rawValue))
        add("oldbuttons", Int(player.oldButtons.rawValue))
        add("latched_buttons", Int(player.latchedButtons.rawValue))
        add("weapon_thunk", player.weaponry.hasActed ? 1 : 0)
        add("weaponstate", player.weaponry.phase.rawValue)
        add("machinegun_shots", player.weaponry.machineGunShots)
        add("grenade_blew_up", player.weaponry.grenadeBlewUp ? 1 : 0)
        add("grenade_time", player.weaponry.grenadeTime)
        add("weapon_sound", Int(player.weaponry.sound.rawValue))
        add("respawn_time", player.respawnTime)
    }

    /// Adds what a player's machine is told of the player (`tell_screen`).
    ///
    /// - Parameter state: What it is told.
    private mutating func readScreen(_ state: PlayerState) {
        add("pm_type", Int(state.movement.kind.rawValue))
        for axis in 0..<3 { add("pm_origin", Int(state.movement.origin[axis])) }
        for axis in 0..<3 { add("pm_velocity", Int(state.movement.velocity[axis])) }
        add("pm_gravity", Int(state.movement.gravity))
        add("viewoffset", state.viewOffset)
        add("kick_angles", state.kickAngles)
        add("gunangles", state.gunAngles)
        add("gunoffset", state.gunOffset)
        add("gunindex", Int(state.gunModel.rawValue))
        add("gunframe", Int(state.gunFrame))
        for index in 0..<4 { add("blend", state.blend[index]) }
        add("fov", state.fieldOfView)
        add("rdflags", Int(state.viewFlags.rawValue))
    }
}
