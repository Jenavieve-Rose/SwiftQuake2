// SPDX-License-Identifier: GPL-2.0-or-later
// The use and drop functions of itemlist, and Drop_Item, of id's game/g_items.c; SelectNextItem and
// ValidateSelectedItem of g_cmds.c.
import Quake2Collision
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// How many frames a power-up lasts.
    private static let powerUpFrames: Int32 = 300

    /// Lets a player use an item.
    ///
    /// - Parameters:
    ///   - index: The item.
    ///   - player: The player, who has it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useItem(
        _ index: ItemIndex, by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch items[index].use {
        case nil: return
        case .weapon: useWeapon(index, by: player, in: &engine)
        case .added(let action):
            let rules = rules
            try rules.useItem(index, by: player, action, world: &self, engine: &engine)
        case .powerArmor: switchPowerArmor(of: player, in: &engine)
        case .quad:
            useUp(index, of: player, in: engine)
            let frames = quadFramesLeft != 0 ? quadFramesLeft : Self.powerUpFrames
            quadFramesLeft = 0
            prolong(\.quadEnd, of: player, by: frames)
            engine.play("items/damage.wav", of: player, on: .item)
        case .breather:
            useUp(index, of: player, in: engine)
            prolong(\.breatherEnd, of: player, by: Self.powerUpFrames)
        case .environmentSuit:
            useUp(index, of: player, in: engine)
            prolong(\.environmentSuitEnd, of: player, by: Self.powerUpFrames)
        case .invulnerability:
            useUp(index, of: player, in: engine)
            prolong(\.invulnerabilityEnd, of: player, by: Self.powerUpFrames)
            engine.play("items/protect.wav", of: player, on: .item)
        case .silencer:
            useUp(index, of: player, in: engine)
            self[player: player]?.weaponry.silencedShots += 30
        }
    }

    /// Takes one of an item from a player.
    ///
    /// - Parameters:
    ///   - index: The item.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func useUp(_ index: ItemIndex, of player: EntityNumber, in engine: borrowing some GameEngine) {
        self[player: player]?.belongings[index] -= 1
        validateSelection(of: player, in: engine)
    }

    /// Lets a power-up last longer, or begin.
    ///
    /// - Parameters:
    ///   - end: The frame in which it ends.
    ///   - player: The player.
    ///   - frames: How many frames it lasts.
    private mutating func prolong(
        _ end: WritableKeyPath<PlayerRecord, Float>, of player: EntityNumber, by frames: Int32
    ) {
        guard var record = self[player: player] else { return }
        let now = Float(level.frameNumber)
        record[keyPath: end] =
            record[keyPath: end] > now
            ? record[keyPath: end] + Float(frames)
            : Float(level.frameNumber + frames)
        self[player: player] = record
    }

    /// Turns a player's power armour on or off (`Use_PowerArmor`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func switchPowerArmor(of player: EntityNumber, in engine: inout some GameEngine) {
        if self[player].flags.contains(.powerArmor) {
            self[player].flags.remove(.powerArmor)
            engine.play("misc/power2.wav", of: player)
            return
        }
        guard let cells = items.index(named: "Cells"), let count = self[player: player]?.belongings[cells],
            count != 0
        else {
            engine.print("No cells for power armor.\n", to: player, level: .high)
            return
        }
        self[player].flags.insert(.powerArmor)
        engine.play("misc/power1.wav", of: player)
    }

    // MARK: Choosing

    /// Chooses another item if the player has none left of the chosen one (`ValidateSelectedItem`).
    ///
    /// The search for another item also moves a player who watches on to the next one to follow, as in id's code. The
    /// choice then stays as it is.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func validateSelection(of player: EntityNumber, in engine: borrowing some GameEngine) {
        guard let belongings = self[player: player]?.belongings, let selected = belongings.selectedItem,
            belongings[selected] == 0
        else { return }
        if self[player: player]?.chaseTarget != nil { return chaseNext(by: player, step: 1, in: engine) }
        let count = ItemCatalogue.limit
        let usable = items.indices.filter { items[$0].use != nil && !items[$0].flags.isEmpty && belongings[$0] != 0 }
        // The search begins after the item that was chosen, and starts again at the end of the list.
        let next = usable.min { left, right in
            let start = Int(selected.rawValue) + 1
            return (Int(left.rawValue) - start + count) % count < (Int(right.rawValue) - start + count) % count
        }
        self[player: player]?.belongings.selectedItem = next
    }

    // MARK: Dropping

    /// Lets a player drop an item.
    ///
    /// - Parameters:
    ///   - index: The item.
    ///   - player: The player, who has it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func dropItem(
        _ index: ItemIndex, by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch items[index].drop {
        case nil: return
        case .weapon: try dropWeapon(index, by: player, in: &engine)
        case .added(let action):
            let rules = rules
            try rules.dropItem(index, by: player, action, world: &self, engine: &engine)
        case .ammunition: try dropAmmunition(index, by: player, in: &engine)
        case .general:
            try throwItem(index, from: player, in: &engine)
            useUp(index, of: player, in: engine)
        case .powerArmor:
            if self[player].flags.contains(.powerArmor), self[player: player]?.belongings[index] == 1 {
                switchPowerArmor(of: player, in: &engine)
            }
            try throwItem(index, from: player, in: &engine)
            useUp(index, of: player, in: engine)
        }
    }

    /// Lets a player drop ammunition (`Drop_Ammo`).
    ///
    /// - Parameters:
    ///   - index: Which ammunition.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    private mutating func dropAmmunition(
        _ index: ItemIndex, by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let dropped = try throwItem(index, from: player, in: &engine)
        guard let belongings = self[player: player]?.belongings else { return }
        let amount = min(belongings[index], items[index].quantity)
        self[dropped].count = amount
        let holdsGrenades = belongings.weapon.map { items[$0].ammunitionKind == .grenades } ?? false
        if holdsGrenades, items[index].ammunitionKind == .grenades, belongings[index] - amount <= 0 {
            engine.print("Can't drop current weapon\n", to: player, level: .high)
            free(dropped, in: &engine)
            return
        }
        self[player: player]?.belongings[index] -= amount
        validateSelection(of: player, in: engine)
    }

    /// Throws an item out in front of an entity (`Drop_Item`).
    ///
    /// - Parameters:
    ///   - index: The item.
    ///   - number: The entity, a player or a monster.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The item's new entity.
    /// - Throws: `EngineError.drop` if the game is full.
    @discardableResult
    mutating func throwItem(
        _ index: ItemIndex, from number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> EntityNumber {
        let dropped = try spawn(in: &engine)
        let item = items[index]
        self[dropped].className = item.className
        self[dropped].item = index
        self[dropped].spawnFlags = ItemSpawnFlags.dropped
        engine[dropped].state.effects = item.worldEffects
        engine[dropped].state.renderFlags = .glows
        engine[dropped].box = Self.itemBox
        if let model = item.worldModel { engine.setModel(model, of: dropped) }
        engine[dropped].solidity = .trigger
        self[dropped].movement = .toss
        self[dropped].touch = .droppedItem
        engine[dropped].owner = engine.reference(to: number)
        let origin = engine[number].state.origin
        let axes = AngleAxes(angles: self[player: number]?.viewAngles ?? engine[number].state.angles)
        engine[dropped].state.origin = origin
        if isPlayer(number) {
            let end = origin.projected(by: SIMD3(24, 0, -16), along: axes)
            let query = TraceQuery(from: origin, to: end, box: Self.itemBox, mask: .solid)
            engine[dropped].state.origin = engine.trace(query, passing: number).trace.end
        }
        self[dropped].velocity = 100 * axes.forward
        self[dropped].velocity.z = 300
        self[dropped].think = .itemMakeTouchable
        self[dropped].nextThink = level.time + 1
        engine.link(dropped)
        return dropped
    }

    /// Lets everyone pick up a dropped item, which disappears after a while in a deathmatch (`drop_make_touchable`).
    ///
    /// - Parameters:
    ///   - number: The item.
    ///   - engine: What the game can ask of the server.
    mutating func makeTouchable(_ number: EntityNumber, in engine: borrowing some GameEngine) {
        self[number].touch = .item
        guard engine.isDeathmatch else { return }
        self[number].nextThink = level.time + 29
        self[number].think = .free
    }
}
