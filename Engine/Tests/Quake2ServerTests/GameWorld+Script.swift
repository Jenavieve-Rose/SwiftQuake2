// SPDX-License-Identifier: GPL-2.0-or-later
// The reference's game_script.c.
import Quake2Foundation
import Quake2Networking
import Quake2Server
import Quake2TestSupport

@testable import Quake2Game

/// What a scripted player does to an entity (`DEED_`).
enum ScriptedDeed: Int {
    /// The player sets it off.
    case use

    /// The player touches it.
    case touch

    /// The player shoots at it.
    case hurt
}

extension GameWorld {
    /// The scripted player.
    static var scripted: EntityNumber { EntityNumber(1) ?? .world }

    /// The number of entities that every level has first: the world, the players, their bodies and the trail.
    private var fixedCount: Int { session.maximumPlayers + 1 + 8 + 8 }

    /// Removes what only a later phase can run, and puts a player into the map (`begin`).
    ///
    /// - Parameters:
    ///   - place: Where the player stands, or `nil` for the map's start.
    ///   - engine: The engine.
    mutating func beginScript(at place: SIMD3<Float>?, in engine: inout ServerEngine) {
        runsPlayers = false
        for index in (session.maximumPlayers + 1)..<engine.entityCount {
            guard let number = EntityNumber(index), engine[number].isInUse else { continue }
            let isWeapon = self[number].item.map { items[$0].flags.contains(.weapon) } ?? false
            if self[number].className == "target_changelevel" || isWeapon { free(number, in: &engine) }
        }
        let player = Self.scripted
        engine[player: player] = SharedPlayer()
        engine[player].isInUse = true
        self[player].className = "player"
        self[player].health = 100
        self[player].maximumHealth = 100
        self[player].vulnerability = .aimedAt
        self[player].movement = .walk
        self[player].mass = 200
        self[player].gravity = 1
        engine[player].solidity = .box
        engine[player].clipMask = .playerSolidMask
        engine[player].box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
        var belongings = Belongings()
        belongings.name = "ranger"
        try? belongings.userInfo.set("male/grunt", forKey: "skin")
        belongings.limits = Self.scriptedLimits
        for index in items.indices { belongings[index] = items[index].flags.contains(.key) ? 1 : 0 }
        self[player: player]?.belongings = belongings
        if let place {
            engine[player].state.origin = place
        } else {
            let start =
                entity(ofClass: "info_player_start", after: nil, in: engine)
                ?? entity(ofClass: "info_player_deathmatch", after: nil, in: engine) ?? .world
            engine[player].state.origin = engine[start].state.origin
            engine[player].state.origin.z += 9
        }
        engine.link(player)
    }

    /// How much ammunition the player can carry.
    private static let scriptedLimits = AmmunitionLimits(
        bullets: 200, shells: 100, rockets: 50, grenades: 50, cells: 200, slugs: 50)

    /// Does something to an entity (`do_deed`).
    ///
    /// - Parameters:
    ///   - deed: What the player does.
    ///   - index: The entity's number.
    ///   - isNear: Whether the player goes there first.
    ///   - engine: The engine.
    /// - Throws: An error if the level ends.
    mutating func perform(
        _ deed: ScriptedDeed, on index: Int, isNear: Bool, in engine: inout ServerEngine
    ) throws {
        let player = Self.scripted
        self[player].health = 100
        if engine.entityCount > 900 { stopDelays(in: &engine) }
        guard index > session.maximumPlayers, let number = EntityNumber(index), engine[number].isInUse else { return }
        if isNear {
            let box = engine[number].absoluteBox
            engine[player].state.origin = (box.minimum + box.maximum) * 0.5
            engine.link(player)
            try touchTriggers(with: player, in: &engine)
            guard engine[number].isInUse else { return }
        }
        switch deed {
        case .use: try use(number, by: player, activator: player, in: &engine)
        case .touch: try touch(number, by: player, contact: nil, in: &engine)
        case .hurt:
            guard self[number].vulnerability != .none else { return }
            let hit = Hit(
                from: player, at: engine[player].state.origin, along: SIMD3(1, 0, 0), damage: 40, knockback: 50,
                cause: CauseOfDeath(rawValue: 2))
            try hurt(number, by: hit, in: &engine)
        }
    }

    /// Removes all delayed targets of a level that is nearly full (`stop_delays`).
    ///
    /// - Parameter engine: The engine.
    private mutating func stopDelays(in engine: inout ServerEngine) {
        for index in fixedCount..<engine.entityCount {
            guard let number = EntityNumber(index), engine[number].isInUse, self[number].className == "DelayedUse"
            else { continue }
            free(number, in: &engine)
        }
    }

    // MARK: Items

    /// Gives the player what each run of the items begins with (`fill_player`).
    ///
    /// - Parameter fill: 0 for nothing, 1 for a little and 2 for all there is.
    private mutating func fillPlayer(_ fill: Int32) {
        let player = Self.scripted
        self[player].health = [50, 100, 160][Int(fill)]
        self[player].maximumHealth = 100
        self[player].flags.remove(.powerArmor)
        guard var belongings = self[player: player]?.belongings else { return }
        for index in items.indices {
            let isAmmunition = items[index].flags.contains(.ammunition)
            belongings[index] = fill == 0 ? 0 : isAmmunition ? (fill == 1 ? 7 : 1000) : fill - 1
        }
        if fill > 0, let armor = items.index(named: fill == 1 ? "Jacket Armor" : "Body Armor") {
            belongings[armor] = 30
        }
        belongings.limits = Self.scriptedLimits
        belongings.selectedItem = nil
        belongings.powerCubes = 0
        self[player: player]?.belongings = belongings
    }

    /// Takes one step of an item's life (`handle_item`).
    ///
    /// - Parameters:
    ///   - item: The item's number, or one of the four behind the last for the kinds of health.
    ///   - fill: What the player has.
    ///   - step: 0 it appears, 1 the player takes it, 2 uses it, 3 drops it, 4 all is removed.
    ///   - entity: The entity that is the item, which the first step sets.
    ///   - engine: The engine.
    /// - Throws: An error if the level ends.
    mutating func handle(
        item: Int, fill: Int32, step: Int, entity: inout EntityNumber, in engine: inout ServerEngine
    ) throws {
        let healths = ["item_health", "item_health_small", "item_health_large", "item_health_mega"]
        let player = Self.scripted
        let count = items.indices.count + 1
        guard let kind = item < count ? items.indices[item - 1] : items.index(named: "Health") else { return }
        let hasItem = (self[player: player]?.belongings[kind] ?? 0) > 0
        if step < 4, items[kind].worldModel == nil, items[kind].name != "Health" { return }
        let isWeapon = items[kind].flags.contains(.weapon)
        switch step {
        case 0:
            fillPlayer(fill)
            entity = try spawn(in: &engine)
            self[entity].className = item < count ? items[kind].className : healths[item - count]
            engine[entity].state.origin = engine[player].state.origin
            try callSpawn(entity, in: &engine)
        case 1: if engine[entity].isInUse, !isWeapon { try touch(entity, by: player, contact: nil, in: &engine) }
        case 2: if hasItem, !isWeapon { try useItem(kind, by: player, in: &engine) }
        case 3: if hasItem, !isWeapon { try dropItem(kind, by: player, in: &engine) }
        default:
            for index in fixedCount..<max(fixedCount, engine.entityCount) {
                guard let number = EntityNumber(index), engine[number].isInUse else { continue }
                free(number, in: &engine)
            }
        }
    }
}
