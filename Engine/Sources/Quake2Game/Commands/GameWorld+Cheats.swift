// SPDX-License-Identifier: GPL-2.0-or-later
// Cmd_Give_f, Cmd_God_f, Cmd_Notarget_f and Cmd_Noclip_f of id's game/g_cmds.c.
import Quake2Commands
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Carries out a command that helps a player to cheat, which a deathmatch forbids unless its operator allows it.
    ///
    /// - Parameters:
    ///   - name: The command in small letters.
    ///   - line: The command with its arguments.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if it is another command.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func runCheat(
        _ name: String, _ line: CommandLine, of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        guard ["give", "god", "notarget", "noclip"].contains(name) else { return false }
        if engine.isDeathmatch, engine.value(of: "cheats") == 0 {
            engine.print(
                "You must run the server with '+set cheats 1' to enable this command.\n", to: player, level: .high)
            return true
        }
        var isOn = false
        switch name {
        case "give":
            try give(line, to: player, in: &engine)
            return true
        case "god":
            self[player].flags.formSymmetricDifference(.godMode)
            isOn = self[player].flags.contains(.godMode)
        case "notarget":
            self[player].flags.formSymmetricDifference(.noTarget)
            isOn = self[player].flags.contains(.noTarget)
        default:
            isOn = self[player].movement != .noClip
            self[player].movement = isOn ? .noClip : .walk
        }
        engine.print("\(name == "god" ? "godmode" : name) \(isOn ? "ON" : "OFF")\n", to: player, level: .high)
        return true
    }

    // MARK: Gifts

    /// Gives a player health, a kind of item, all items, or one of them (`Cmd_Give_f`).
    ///
    /// - Parameters:
    ///   - line: The command, such as `give all` or `give shells 20`.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func give(
        _ line: CommandLine, to player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let name = line.argumentText
        let givesAll = name.isEqualIgnoringASCIICase(to: "all")
        let amount = line.arguments.count == 3 ? Int32(cText: line[2]) : nil
        if givesAll || line[1].isEqualIgnoringASCIICase(to: "health") {
            self[player].health = amount ?? self[player].maximumHealth
            if !givesAll { return }
        }
        let kinds = ["weapons", "ammo", "armor", "Power Shield"]
        for kind in kinds where givesAll || name.isEqualIgnoringASCIICase(to: kind) {
            switch kind {
            case "weapons":
                for index in presents(.weapon) { self[player: player]?.belongings[index] += 1 }
            case "ammo":
                for index in presents(.ammunition) { _ = addAmmunition(1000, of: index, to: player) }
            case "armor": giveArmor(to: player)
            default:
                if let shield = items.index(named: kind) { try hand(shield, to: player, in: &engine) }
            }
            if !givesAll { return }
        }
        guard givesAll else { return try giveItem(name, or: line[1], amount: amount, to: player, in: &engine) }
        for index in items.indices where items[index].pickUp != nil {
            guard items[index].flags.isDisjoint(with: [.armor, .weapon, .ammunition]) else { continue }
            self[player: player]?.belongings[index] = 1
        }
    }

    /// Returns all items of a kind that can be picked up.
    ///
    /// - Parameter kind: The kind.
    /// - Returns: The items.
    private func presents(_ kind: ItemFlags) -> [ItemIndex] {
        items.indices.filter { items[$0].pickUp != nil && !items[$0].flags.isDisjoint(with: kind) }
    }

    /// Gives a player the best armour in place of the others.
    ///
    /// - Parameter player: The player.
    private mutating func giveArmor(to player: EntityNumber) {
        for name in ["Jacket Armor", "Combat Armor"] {
            if let index = items.index(named: name) { self[player: player]?.belongings[index] = 0 }
        }
        guard let body = items.index(named: "Body Armor") else { return }
        let count = items[body].armor?.maximumCount ?? 0
        self[player: player]?.belongings[body] = count
    }

    /// Gives a player one item by its name.
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - word: The first word of it, which is tried if nothing has the whole name.
    ///   - amount: How much ammunition the player has afterwards, or `nil` to add a box.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func giveItem(
        _ name: String, or word: String, amount: Int32?, to player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let index = items.index(named: name) ?? items.index(named: word) else {
            return engine.print("unknown item\n", to: player, level: .high)
        }
        guard items[index].pickUp != nil else {
            return engine.print("non-pickup item\n", to: player, level: .high)
        }
        guard items[index].flags.contains(.ammunition) else { return try hand(index, to: player, in: &engine) }
        let count = self[player: player]?.belongings[index] ?? 0
        let total = amount ?? count &+ items[index].quantity
        self[player: player]?.belongings[index] = total
    }

    /// Makes an item and lets a player pick it up at once.
    ///
    /// - Parameters:
    ///   - index: The item.
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func hand(
        _ index: ItemIndex, to player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        let gift = try spawn(in: &engine)
        self[gift].className = items[index].className
        spawnItem(gift, index, in: &engine)
        try touchItem(gift, by: player, in: &engine)
        if engine[gift].isInUse { free(gift, in: &engine) }
    }
}
