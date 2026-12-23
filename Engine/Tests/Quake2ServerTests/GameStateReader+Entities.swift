// SPDX-License-Identifier: GPL-2.0-or-later
// tell_entity of the reference's game_state.c.
import Quake2Collision
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport

@testable import Quake2Server

/// The state of one entity, in the order in which the reference gives it.
extension GameStateReader {
    /// Adds the part of an entity that the server sees.
    ///
    /// - Parameters:
    ///   - entity: The entity.
    ///   - engine: The engine with the entities.
    mutating func read(_ entity: SharedEntity, in engine: ServerEngine) {
        add("origin", entity.state.origin)
        add("angles", entity.state.angles)
        add("old_origin", entity.state.oldOrigin)
        add("modelindex", Int(entity.state.model.rawValue))
        add("modelindex2", Int(entity.state.model2.rawValue))
        add("frame", Int(entity.state.frame))
        add("skinnum", Int(entity.state.skin))
        add("effects", Int(entity.state.effects.rawValue))
        add("renderfx", Int(entity.state.renderFlags.rawValue))
        add("s.solid", Int(entity.state.solid))
        add("sound", Int(entity.state.sound.rawValue))
        add("event", Int(entity.state.event.rawValue))
        add("linkcount", entity.linkCount)
        add("svflags", entity.flags.rawValue)
        add("mins", entity.box.minimum)
        add("maxs", entity.box.maximum)
        add("absmin", entity.absoluteBox.minimum)
        add("absmax", entity.absoluteBox.maximum)
        add("size", entity.size)
        add("solid", entity.solidity.rawValue)
        add("clipmask", Int(entity.clipMask.rawValue))
        add("owner", entity.owner, in: engine)
    }

    /// Adds what the map says about an entity.
    ///
    /// - Parameter entity: The entity.
    mutating func readKeys(of entity: GameEntity) {
        add("classname", entity.className)
        add("model", entity.keys.model)
        add("message", entity.keys.message)
        add("target", entity.keys.target)
        add("targetname", entity.keys.name)
        add("killtarget", entity.keys.killTarget)
        add("team", entity.keys.team)
        add("pathtarget", entity.keys.pathTarget)
        add("deathtarget", entity.keys.deathTarget)
        add("combattarget", entity.keys.combatTarget)
        add("map", entity.keys.map)
        add("spawnflags", entity.spawnFlags)
        add("flags", Int32(bitPattern: entity.flags.rawValue))
        add("item", Int(entity.item?.rawValue ?? 0))
    }

    /// Adds what an entity does.
    ///
    /// - Parameters:
    ///   - entity: The entity.
    ///   - isPlayer: Whether it is a player, whose pain and death the reference leaves out.
    mutating func readActions(of entity: GameEntity, isPlayer: Bool) {
        add(action: "prethink", entity.preThink)
        add(action: "think", entity.think)
        add("nextthink", entity.nextThink)
        add(action: "blocked", entity.blocked)
        add(action: "touch", entity.touch)
        add(action: "use", entity.use)
        add(action: "pain", isPlayer ? nil : entity.pain)
        add(action: "die", isPlayer ? nil : entity.death)
    }

    /// Adds how an entity moves.
    ///
    /// - Parameters:
    ///   - entity: The entity.
    ///   - engine: The engine with the entities.
    mutating func readMovement(of entity: GameEntity, in engine: ServerEngine) {
        add("movetype", entity.movement.rawValue)
        add("velocity", entity.velocity)
        add("avelocity", entity.angularVelocity)
        add("gravity", entity.gravity)
        add("mass", entity.mass)
        add("movedir", entity.moveDirection)
        add("move_origin", entity.muzzleOffset)
        add("move_angles", entity.aimAngles)
        add("pos1", entity.firstPosition)
        add("pos2", entity.secondPosition)
        add("speed", entity.speed)
        add("accel", entity.acceleration)
        add("decel", entity.deceleration)
        add("groundentity", entity.ground, in: engine)
        if let ground = engine.entity(entity.ground), engine[ground].isInUse {
            add("groundentity_linkcount", entity.groundLinkCount)
        }
        add("watertype", Int(entity.liquid.rawValue))
        add("waterlevel", entity.liquidDepth)
    }

    /// Adds what the game knows of a player.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - state: What the player's machine knows.
    mutating func read(_ player: PlayerRecord, _ state: PlayerState) {
        let belongings = player.belongings
        add("selected_item", belongings.selectedItem.map { Int($0.rawValue) } ?? -1)
        for count in belongings.inventory { add("inventory", count) }
        add("max_bullets", belongings.limits.bullets)
        add("max_shells", belongings.limits.shells)
        add("max_rockets", belongings.limits.rockets)
        add("max_grenades", belongings.limits.grenades)
        add("max_cells", belongings.limits.cells)
        add("max_slugs", belongings.limits.slugs)
        add("pers.power_cubes", belongings.powerCubes)
        add("newweapon", Int(player.weaponry.nextWeapon?.rawValue ?? 0))
        add("damage_armor", player.harm.armor)
        add("damage_parmor", player.harm.powerArmor)
        add("damage_blood", player.harm.blood)
        add("damage_knockback", player.harm.knockback)
        add("damage_from", player.harm.source)
        add("v_angle", player.viewAngles)
        add("oldvelocity", player.oldVelocity)
        add("bonus_alpha", player.pickUpFlash)
        add("quad_framenum", player.quadEnd)
        add("invincible_framenum", player.invulnerabilityEnd)
        add("breather_framenum", player.breatherEnd)
        add("enviro_framenum", player.environmentSuitEnd)
        add("silencer_shots", player.weaponry.silencedShots)
        add("pickup_msg_time", player.pickUpMessageEnd)
        add("pm_flags", Int(state.movement.flags.rawValue))
        add("pm_time", Int(state.movement.timer))
        for axis in 0..<3 { add("delta_angles", Int(state.movement.angleOffsets[axis])) }
        add("viewangles", state.viewAngles)
        for index in 0..<32 { add("stats", Int(state.statistics[index])) }
    }

    /// Adds the state of a mover.
    ///
    /// - Parameter mover: The state.
    mutating func read(_ mover: MoverState) {
        add("start_origin", mover.startOrigin)
        add("start_angles", mover.startAngles)
        add("end_origin", mover.endOrigin)
        add("end_angles", mover.endAngles)
        add("sound_start", Int(mover.startSound.rawValue))
        add("sound_middle", Int(mover.middleSound.rawValue))
        add("sound_end", Int(mover.endSound.rawValue))
        add("moveinfo.accel", mover.acceleration)
        add("moveinfo.speed", mover.speed)
        add("moveinfo.decel", mover.deceleration)
        add("moveinfo.distance", mover.distance)
        add("moveinfo.wait", mover.wait)
        add("moveinfo.state", mover.phase.rawValue)
        add("moveinfo.dir", mover.direction)
        add("current_speed", mover.currentSpeed)
        add("move_speed", mover.moveSpeed)
        add("next_speed", mover.nextSpeed)
        add("remaining_distance", mover.remainingDistance)
        add("decel_distance", mover.decelerationDistance)
        add(action: "endfunc", mover.ending)
    }

    /// Adds how an entity is hurt and hurts.
    ///
    /// - Parameter entity: The entity.
    mutating func readHarm(of entity: GameEntity) {
        add("health", entity.health)
        add("max_health", entity.maximumHealth)
        add("gib_health", entity.gibHealth)
        add("takedamage", entity.vulnerability.rawValue)
        add("deadflag", entity.life.rawValue)
        add("dmg", entity.damage)
        add("radius_dmg", entity.radiusDamage)
        add("dmg_radius", entity.damageRadius)
    }

    /// Adds the other entities that an entity knows.
    ///
    /// - Parameters:
    ///   - entity: The entity.
    ///   - engine: The engine with the entities.
    mutating func readOthers(of entity: GameEntity, in engine: ServerEngine) {
        add("target_ent", entity.targetEntity, in: engine)
        add("goalentity", entity.goal, in: engine)
        add("movetarget", entity.moveTarget, in: engine)
        add("enemy", entity.enemy, in: engine)
        add("oldenemy", entity.oldEnemy, in: engine)
        add("activator", entity.activator, in: engine)
        add("teamchain", entity.nextInTeam, in: engine)
        add("teammaster", entity.teamLeader, in: engine)
    }

    /// Adds the times and the other numbers of an entity.
    ///
    /// - Parameter entity: The entity.
    mutating func readNumbers(of entity: GameEntity) {
        add("timestamp", entity.timestamp)
        add("wait", entity.wait)
        add("delay", entity.delay)
        add("random", entity.randomWait)
        add("touch_debounce_time", entity.nextTouch)
        add("pain_debounce_time", entity.nextPain)
        add("damage_debounce_time", entity.nextLiquidDamage)
        add("fly_sound_debounce_time", entity.nextWindSound)
        add("last_move_time", entity.lastMoveTime)
        add("air_finished", entity.airEnd)
        add("powerarmor_time", entity.powerArmorGlowEnd)
        add("count", entity.count)
        add("sounds", entity.soundSet)
        add("style", entity.style)
        add("noise_index", Int(entity.noise.rawValue))
        add("volume", entity.volume)
        add("attenuation", entity.attenuation)
        add("viewheight", entity.viewHeight)
        add("yaw_speed", entity.yawSpeed)
        add("ideal_yaw", entity.idealYaw)
        add("aiflags", entity.monster.flags.rawValue)
        add("pausetime", entity.monster.pauseEnd)
        add("power_armor_type", entity.monster.powerArmor.rawValue)
        add("power_armor_power", entity.monster.powerArmorCharge)
    }
}
