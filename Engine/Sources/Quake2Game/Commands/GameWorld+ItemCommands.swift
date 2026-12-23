// SPDX-License-Identifier: GPL-2.0-or-later
// Cmd_Use_f, Cmd_Drop_f, Cmd_InvUse_f, Cmd_InvDrop_f, SelectNextItem, SelectPrevItem and the commands for weapons of
// id's game/g_cmds.c.
import Quake2Commands
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Carries out a command about a player's items.
    ///
    /// - Parameters:
    ///   - name: The command in small letters.
    ///   - line: The command with its arguments.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if it is another command.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func runItemCommand(
        _ name: String, _ line: CommandLine, of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        switch name {
        case "use":
            if let item = carriedItem(line.argumentText, of: player, isWanted: { $0.use != nil }, "usable", in: &engine)
            {
                try useItem(item, by: player, in: &engine)
            }
        case "drop":
            if let item = carriedItem(
                line.argumentText, of: player, isWanted: { $0.drop != nil }, "dropable", in: &engine)
            {
                try dropItem(item, by: player, in: &engine)
            }
        case "inven": switchInventory(of: player, in: &engine)
        case "invnext": selectItem(of: player, step: 1, in: engine)
        case "invprev": selectItem(of: player, step: -1, in: engine)
        case "invnextw": selectItem(of: player, step: 1, .weapon, in: engine)
        case "invprevw": selectItem(of: player, step: -1, .weapon, in: engine)
        case "invnextp": selectItem(of: player, step: 1, .powerUp, in: engine)
        case "invprevp": selectItem(of: player, step: -1, .powerUp, in: engine)
        case "invuse": try useSelection(of: player, in: &engine)
        case "invdrop": try dropSelection(of: player, in: &engine)
        // The numbers of the weapons go down from the best, so that the one before has the higher number.
        case "weapprev": try changeWeapon(of: player, step: 1, in: &engine)
        case "weapnext": try changeWeapon(of: player, step: -1, in: &engine)
        case "weaplast": try useLastWeapon(of: player, in: &engine)
        default: return false
        }
        return true
    }

    // MARK: Items by name

    /// Returns an item that a player names, or tells the player why it isn't there.
    ///
    /// - Parameters:
    ///   - name: What the player calls it.
    ///   - player: The player.
    ///   - isWanted: Returns whether an item can be used or dropped.
    ///   - quality: The word for that in the message.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The item, of which the player has some; or `nil`.
    private func carriedItem(
        _ name: String, of player: EntityNumber, isWanted: (Item) -> Bool, _ quality: String,
        in engine: inout some GameEngine
    ) -> ItemIndex? {
        guard let index = items.index(named: name) else {
            engine.print("unknown item: \(name)\n", to: player, level: .high)
            return nil
        }
        guard isWanted(items[index]) else {
            engine.print("Item is not \(quality).\n", to: player, level: .high)
            return nil
        }
        guard let count = self[player: player]?.belongings[index], count != 0 else {
            engine.print("Out of item: \(name)\n", to: player, level: .high)
            return nil
        }
        return index
    }

    // MARK: The chosen item

    /// Chooses the next or the last item that a player can use, or another player to follow
    /// (`SelectNextItem` and `SelectPrevItem`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - step: 1 for the next one, -1 for the one before.
    ///   - kind: The kind of item, or `nil` for any.
    ///   - engine: What the game can ask of the server.
    private mutating func selectItem(
        of player: EntityNumber, step: Int, _ kind: ItemFlags? = nil, in engine: borrowing some GameEngine
    ) {
        guard let record = self[player: player] else { return }
        if record.chaseTarget != nil { return chaseNext(by: player, step: step, in: engine) }
        let count = ItemCatalogue.limit
        let start = record.belongings.selectedItem.map { Int($0.rawValue) } ?? -1
        for distance in 1...count {
            let place = (start + step * distance + 2 * count) % count
            let index = ItemIndex(rawValue: UInt8(place))
            guard items.indices.contains(index), record.belongings[index] != 0, items[index].use != nil else {
                continue
            }
            let flags = items[index].flags
            guard kind.map({ !flags.isDisjoint(with: $0) }) ?? !flags.isEmpty else { continue }
            self[player: player]?.belongings.selectedItem = index
            return
        }
        self[player: player]?.belongings.selectedItem = nil
    }

    /// Lets a player use the chosen item (`Cmd_InvUse_f`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func useSelection(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        validateSelection(of: player, in: engine)
        guard let index = self[player: player]?.belongings.selectedItem else {
            return engine.print("No item to use.\n", to: player, level: .high)
        }
        guard items[index].use != nil else {
            return engine.print("Item is not usable.\n", to: player, level: .high)
        }
        try useItem(index, by: player, in: &engine)
    }

    /// Lets a player drop the chosen item (`Cmd_InvDrop_f`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func dropSelection(
        of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        validateSelection(of: player, in: engine)
        guard let index = self[player: player]?.belongings.selectedItem else {
            return engine.print("No item to drop.\n", to: player, level: .high)
        }
        guard items[index].drop != nil else {
            return engine.print("Item is not dropable.\n", to: player, level: .high)
        }
        try dropItem(index, by: player, in: &engine)
    }

    // MARK: Weapons

    /// Lets a player take up the next weapon or the one before (`Cmd_WeapPrev_f` and `Cmd_WeapNext_f`).
    ///
    /// All other weapons are tried in turn, and the last one that has ammunition is taken. Since the search begins on
    /// the far side, that is the one beside the current weapon.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - step: 1 to search upwards from the current weapon, -1 downwards.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func changeWeapon(
        of player: EntityNumber, step: Int, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let current = self[player: player]?.belongings.weapon else { return }
        let count = ItemCatalogue.limit
        for distance in 1...count {
            let place = (Int(current.rawValue) + step * distance + count) % count
            let index = ItemIndex(rawValue: UInt8(place))
            guard items.indices.contains(index), isUsableWeapon(index, of: player) else { continue }
            try useItem(index, by: player, in: &engine)
            if self[player: player]?.belongings.weapon == index { return }
        }
    }

    /// Lets a player take up the weapon that was in use before the current one (`Cmd_WeapLast_f`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func useLastWeapon(of player: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        guard let belongings = self[player: player]?.belongings, belongings.weapon != nil,
            let last = belongings.lastWeapon, isUsableWeapon(last, of: player)
        else { return }
        try useItem(last, by: player, in: &engine)
    }

    /// Returns whether a player has an item that is a weapon.
    ///
    /// - Parameters:
    ///   - index: The item.
    ///   - player: The player.
    /// - Returns: `true` if so.
    private func isUsableWeapon(_ index: ItemIndex, of player: EntityNumber) -> Bool {
        guard let count = self[player: player]?.belongings[index], count != 0 else { return false }
        return items[index].use != nil && items[index].flags.contains(.weapon)
    }
}
