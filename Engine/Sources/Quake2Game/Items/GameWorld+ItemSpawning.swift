// SPDX-License-Identifier: GPL-2.0-or-later
// PrecacheItem, SpawnItem, droptofloor, SetRespawn, DoRespawn, Use_Item and SP_item_health of id's game/g_items.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The meaning of an item's ``GameEntity/spawnFlags`` (`ITEM_` and `DROPPED_`).
    enum ItemSpawnFlags {
        /// It appears when it is set off (`ITEM_TRIGGER_SPAWN`).
        static let appearsLater: Int32 = 1

        /// It can only be looked at (`ITEM_NO_TOUCH`).
        static let noTouch: Int32 = 2

        /// It was dropped (`DROPPED_ITEM`).
        static let dropped: Int32 = 0x1_0000

        /// It was dropped by a player who died (`DROPPED_PLAYER_ITEM`).
        static let droppedByDead: Int32 = 0x2_0000

        /// Its targets have gone off (`ITEM_TARGETS_USED`).
        static let targetsUsed: Int32 = 0x4_0000
    }

    /// The box of every item.
    static let itemBox = BoundingBox(from: SIMD3(repeating: -15), to: SIMD3(repeating: 15))

    /// Has the server load everything that an item needs (`PrecacheItem`).
    ///
    /// - Parameters:
    ///   - index: The item, or `nil` for nothing.
    ///   - engine: What the game can ask of the server.
    func loadFiles(of index: ItemIndex?, in engine: inout some GameEngine) {
        guard let index else { return }
        let item = items[index]
        if let sound = item.pickUpSound { _ = engine.soundIndex(named: sound) }
        if let model = item.worldModel { _ = engine.modelIndex(named: model) }
        if let model = item.viewModel { _ = engine.modelIndex(named: model) }
        _ = engine.imageIndex(named: item.icon)
        if let name = item.ammunition, let ammunition = items.index(named: name), ammunition != index {
            loadFiles(of: ammunition, in: &engine)
        }
        for file in item.files {
            switch file.suffix(3) {
            case "md2", "sp2": _ = engine.modelIndex(named: file)
            case "wav": _ = engine.soundIndex(named: file)
            case "pcx": _ = engine.imageIndex(named: file)
            default: break
            }
        }
    }

    /// Makes an entity an item, which falls to the floor once everything else is there (`SpawnItem`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - index: The item.
    ///   - engine: What the game can ask of the server.
    mutating func spawnItem(_ number: EntityNumber, _ index: ItemIndex, in engine: inout some GameEngine) {
        loadFiles(of: index, in: &engine)
        let isPowerCube = self[number].className == "key_power_cube"
        if self[number].spawnFlags != 0, !isPowerCube {
            self[number].spawnFlags = 0
            let place = engine[number].state.origin.consoleText
            engine.log("\(self[number].className ?? "") at \(place) has invalid spawnflags set\n")
        }
        if engine.isDeathmatch, isForbidden(index, of: number, by: engine.deathmatchRules) {
            free(number, in: &engine)
            return
        }
        if engine.isCooperative {
            if isPowerCube {
                // Each cube gets a bit of its own, so that a player can't take one twice.
                self[number].spawnFlags |= 1 &<< (8 &+ level.powerCubeCount)
                level.powerCubeCount += 1
            }
            if items[index].flags.contains(.staysInCooperative) { items[index].drop = nil }
        }
        self[number].item = index
        self[number].nextThink = level.time(after: 2 * LevelState.frameTime)
        self[number].think = .itemDropToFloor
        engine[number].state.effects = items[index].worldEffects
        engine[number].state.renderFlags = .glows
        if let model = self[number].keys.model { _ = engine.modelIndex(named: model) }
    }

    /// Returns whether the rules of a deathmatch forbid an item.
    ///
    /// - Parameters:
    ///   - index: The item.
    ///   - number: The entity that would be the item.
    ///   - rules: The rules.
    /// - Returns: `true` if the item stays away.
    private func isForbidden(_ index: ItemIndex, of number: EntityNumber, by rules: DeathmatchRules) -> Bool {
        switch items[index].pickUp {
        case .armor, .powerArmor: if rules.contains(.noArmor) { return true }
        case .powerUp: if rules.contains(.noPowerUps) { return true }
        case .health, .adrenaline, .ancientHead: if rules.contains(.noHealth) { return true }
        default: break
        }
        let isOnlyAmmunition = items[index].flags == .ammunition
        return rules.contains(.infiniteAmmunition)
            && (isOnlyAmmunition || self[number].className == "weapon_bfg")
    }

    /// Makes an entity one of the four kinds of health (`SP_item_health` and the others).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: Which kind.
    ///   - engine: What the game can ask of the server.
    mutating func spawnHealth(_ number: EntityNumber, _ kind: HealthKind, in engine: inout some GameEngine) {
        if engine.isDeathmatch, engine.deathmatchRules.contains(.noHealth) {
            free(number, in: &engine)
            return
        }
        self[number].keys.model = kind.model
        self[number].count = kind.amount
        if let health = items.index(named: "Health") { spawnItem(number, health, in: &engine) }
        self[number].style = kind.style ?? self[number].style
        _ = engine.soundIndex(named: kind.sound)
    }

    /// Puts an item on the floor below it (`droptofloor`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - engine: What the game can ask of the server.
    mutating func dropToFloor(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].box = Self.itemBox
        let itemModel = self[number].item.flatMap { items[$0].worldModel }
        if let model = self[number].keys.model ?? itemModel { engine.setModel(model, of: number) }
        engine[number].solidity = .trigger
        self[number].movement = .toss
        self[number].touch = .item
        let start = engine[number].state.origin
        let end = start + SIMD3(0, 0, -128)
        let query = TraceQuery(from: start, to: end, box: engine[number].box, mask: .solidMask)
        let trace = engine.trace(query, passing: number).trace
        if trace.startsSolid {
            engine.log("droptofloor: \(self[number].className ?? "") startsolid at \(start.consoleText)\n")
            free(number, in: &engine)
            return
        }
        engine[number].state.origin = trace.end
        if self[number].keys.team != nil { joinGroup(number, in: &engine) }
        if self[number].spawnFlags & ItemSpawnFlags.noTouch != 0 {
            engine[number].solidity = .box
            self[number].touch = nil
            engine[number].state.effects.remove(.rotates)
            engine[number].state.renderFlags.remove(.glows)
        }
        if self[number].spawnFlags & ItemSpawnFlags.appearsLater != 0 {
            engine[number].flags.insert(.hidden)
            engine[number].solidity = .none
            self[number].use = .item
        }
        engine.link(number)
    }

    /// Hides an item of a group, of which only one at a time is there.
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - engine: What the game can ask of the server.
    private mutating func joinGroup(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].flags.remove(.followsTeam)
        self[number].chain = self[number].nextInTeam
        self[number].nextInTeam = nil
        engine[number].flags.insert(.hidden)
        engine[number].solidity = .none
        if engine.entity(self[number].teamLeader) == number {
            self[number].nextThink = level.time(after: LevelState.frameTime)
            self[number].think = .itemRespawn
        }
    }

    /// Hides an item until it comes back (`SetRespawn`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - delay: The seconds until it is back.
    ///   - engine: What the game can ask of the server.
    mutating func hideItem(_ number: EntityNumber, for delay: Float, in engine: inout some GameEngine) {
        self[number].flags.insert(.respawns)
        engine[number].flags.insert(.hidden)
        engine[number].solidity = .none
        self[number].nextThink = level.time + delay
        self[number].think = .itemRespawn
        engine.link(number)
    }

    /// Lets an item come back, or another one of its group (`DoRespawn`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - engine: What the game can ask of the server.
    mutating func respawnItem(_ number: EntityNumber, in engine: inout some GameEngine) {
        var item = number
        if self[number].keys.team != nil {
            var group: [EntityNumber] = []
            var next = engine.entity(self[number].teamLeader)
            while let member = next {
                group.append(member)
                next = engine.entity(self[member].chain)
            }
            // id's code divided by 0 when the group's first item was gone.
            if !group.isEmpty { item = group[Int(random.next()) % group.count] }
        }
        engine[item].flags.remove(.hidden)
        engine[item].solidity = .trigger
        engine.link(item)
        engine[item].state.event = .itemRespawn
    }

    /// Lets a hidden item appear (`Use_Item`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - engine: What the game can ask of the server.
    mutating func showItem(_ number: EntityNumber, in engine: inout some GameEngine) {
        engine[number].flags.remove(.hidden)
        self[number].use = nil
        let isOnlySeen = self[number].spawnFlags & ItemSpawnFlags.noTouch != 0
        engine[number].solidity = isOnlySeen ? .box : .trigger
        self[number].touch = isOnlySeen ? nil : .item
        engine.link(number)
    }
}

/// The four kinds of health that maps place.
enum HealthKind: Sendable {
    /// Two points, above the usual health too (`item_health_small`).
    case small

    /// Ten points (`item_health`).
    case medium

    /// 25 points (`item_health_large`).
    case large

    /// 100 points above the usual health, which wear off (`item_health_mega`).
    case mega

    /// How much health it gives.
    var amount: Int32 {
        switch self {
        case .small: 2
        case .medium: 10
        case .large: 25
        case .mega: 100
        }
    }

    /// Its model.
    var model: String {
        switch self {
        case .small: "models/items/healing/stimpack/tris.md2"
        case .medium: "models/items/healing/medium/tris.md2"
        case .large: "models/items/healing/large/tris.md2"
        case .mega: "models/items/mega_h/tris.md2"
        }
    }

    /// The sound of taking it.
    var sound: String {
        switch self {
        case .small: "items/s_health.wav"
        case .medium: "items/n_health.wav"
        case .large: "items/l_health.wav"
        case .mega: "items/m_health.wav"
        }
    }

    /// Whether it ignores the most health and wears off, or `nil` to keep what the map says.
    var style: Int32? {
        switch self {
        case .small: GameWorld.healthIgnoresMaximum
        case .medium, .large: nil
        case .mega: GameWorld.healthIgnoresMaximum | GameWorld.healthWearsOff
        }
    }
}

extension GameWorld {
    /// The health can rise above its usual limit (`HEALTH_IGNORE_MAX`).
    static let healthIgnoresMaximum: Int32 = 1

    /// The health wears off (`HEALTH_TIMED`).
    static let healthWearsOff: Int32 = 2
}
