// SPDX-License-Identifier: GPL-2.0-or-later
// G_SetStats, G_CheckChaseStats and G_SetSpectatorStats of id's game/p_hud.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Works out the numbers and pictures of a player's status bar (`G_SetStats`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func showStatistics(of player: EntityNumber, in engine: inout some GameEngine) {
        guard let record = self[player: player], var numbers = engine[player: player]?.state.statistics else { return }
        numbers[PlayerStatistic.healthIcon] = Int16(level.healthPicture)
        numbers[PlayerStatistic.health] = Int16(truncatingIfNeeded: self[player].health)
        let ammunition = record.weaponry.ammunition
        numbers[PlayerStatistic.ammunitionIcon] = icon(of: ammunition, in: &engine)
        numbers[PlayerStatistic.ammunition] =
            ammunition.map { Int16(truncatingIfNeeded: record.belongings[$0]) } ?? 0
        showArmor(of: player, in: &numbers, engine: &engine)
        if level.time > record.pickUpMessageEnd {
            numbers[PlayerStatistic.pickUpIcon] = 0
            numbers[PlayerStatistic.pickUpName] = 0
        }
        showTimer(of: record, in: &numbers, engine: &engine)
        let selected = record.belongings.selectedItem
        numbers[PlayerStatistic.selectedIcon] = icon(of: selected, in: &engine)
        numbers[PlayerStatistic.selectedItem] = selected.map { Int16($0.rawValue) } ?? -1
        numbers[PlayerStatistic.layouts] = layouts(of: record, in: engine)
        numbers[PlayerStatistic.frags] = Int16(truncatingIfNeeded: record.visit.score)
        let hidesWeapon =
            record.belongings.hand == .center || (engine[player: player]?.state.fieldOfView ?? 0) > 91
        if record.belongings.objectiveBlinks != 0, level.frameNumber & 8 != 0 {
            numbers[PlayerStatistic.helpIcon] = Int16(engine.imageIndex(named: "i_help"))
        } else {
            numbers[PlayerStatistic.helpIcon] = hidesWeapon ? icon(of: record.belongings.weapon, in: &engine) : 0
        }
        numbers[PlayerStatistic.spectator] = 0
        engine[player: player]?.state.statistics = numbers
    }

    /// Returns the picture of an item.
    ///
    /// - Parameters:
    ///   - index: The item, or `nil` for none.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The picture's number, or 0.
    private func icon(of index: ItemIndex?, in engine: inout some GameEngine) -> Int16 {
        guard let index else { return 0 }
        return Int16(engine.imageIndex(named: items[index].icon))
    }

    /// Shows a player's armour, by turns with the power armour if the player has both.
    ///
    /// Without cells the power armour turns itself off.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - numbers: The statistics.
    ///   - engine: What the game can ask of the server.
    private mutating func showArmor(
        of player: EntityNumber, in numbers: inout SIMD32<Int16>, engine: inout some GameEngine
    ) {
        var cells: Int32?
        if powerArmor(of: player) != .none, let index = items.index(named: "Cells") {
            cells = self[player: player]?.belongings[index]
            if cells == 0 {
                self[player].flags.remove(.powerArmor)
                engine.play("misc/power2.wav", of: player, on: .item)
                cells = nil
            }
        }
        let worn = armor(of: player)
        if let cells, worn == nil || level.frameNumber & 8 != 0 {
            numbers[PlayerStatistic.armorIcon] = Int16(engine.imageIndex(named: "i_powershield"))
            numbers[PlayerStatistic.armor] = Int16(truncatingIfNeeded: cells)
            return
        }
        numbers[PlayerStatistic.armorIcon] = icon(of: worn, in: &engine)
        let count = worn.flatMap { self[player: player]?.belongings[$0] } ?? 0
        numbers[PlayerStatistic.armor] = Int16(truncatingIfNeeded: count)
    }

    /// Shows how long the first power-up still works.
    ///
    /// - Parameters:
    ///   - record: What the game keeps of the player.
    ///   - numbers: The statistics.
    ///   - engine: What the game can ask of the server.
    private func showTimer(
        of record: PlayerRecord, in numbers: inout SIMD32<Int16>, engine: inout some GameEngine
    ) {
        let now = Float(level.frameNumber)
        let timers = [
            (record.quadEnd, "p_quad"), (record.invulnerabilityEnd, "p_invulnerability"),
            (record.environmentSuitEnd, "p_envirosuit"), (record.breatherEnd, "p_rebreather"),
        ]
        guard let (end, name) = timers.first(where: { $0.0 > now }) else {
            numbers[PlayerStatistic.timerIcon] = 0
            numbers[PlayerStatistic.timer] = 0
            return
        }
        numbers[PlayerStatistic.timerIcon] = Int16(engine.imageIndex(named: name))
        numbers[PlayerStatistic.timer] = Int16(truncatingIfNeeded: Int32(truncatingLikeX86: Double((end - now) / 10)))
    }

    /// Returns what covers a player's screen.
    ///
    /// - Parameters:
    ///   - record: What the game keeps of the player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: 1 for a layout such as the scores, and 2 more for the inventory.
    private func layouts(of record: PlayerRecord, in engine: borrowing some GameEngine) -> Int16 {
        let isAlive = record.belongings.savedHealth > 0
        var hasLayout = !record.panels.isDisjoint(with: [.scores, .help])
        if engine.isDeathmatch {
            hasLayout = !isAlive || level.intermissionStart != 0 || record.panels.contains(.scores)
        }
        return (hasLayout ? 1 : 0) | (record.panels.contains(.inventory) && isAlive ? 2 : 0)
    }

    /// Shows all who follow a player the player's status bar (`G_CheckChaseStats`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func copyStatistics(ofChased player: EntityNumber, in engine: inout some GameEngine) {
        for index in 1...session.maximumPlayers {
            guard let watcher = EntityNumber(index), engine[watcher].isInUse,
                engine.entity(self[player: watcher]?.chaseTarget) == player,
                let numbers = engine[player: player]?.state.statistics
            else { continue }
            engine[player: watcher]?.state.statistics = numbers
            showSpectatorStatistics(of: watcher, in: &engine)
        }
    }

    /// Works out the status bar of a player who only watches (`G_SetSpectatorStats`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    mutating func showSpectatorStatistics(of player: EntityNumber, in engine: inout some GameEngine) {
        guard let record = self[player: player] else { return }
        let target = engine.entity(record.chaseTarget)
        if target == nil { showStatistics(of: player, in: &engine) }
        let isAlive = record.belongings.savedHealth > 0
        let hasLayout = !isAlive || level.intermissionStart != 0 || record.panels.contains(.scores)
        let layouts: Int16 = (hasLayout ? 1 : 0) | (record.panels.contains(.inventory) && isAlive ? 2 : 0)
        engine[player: player]?.state.statistics[PlayerStatistic.spectator] = 1
        engine[player: player]?.state.statistics[PlayerStatistic.layouts] = layouts
        var name: Int16 = 0
        if let target, engine[target].isInUse, let skin = ConfigStringIndex.playerSkin(target.index - 1) {
            name = Int16(truncatingIfNeeded: skin.rawValue)
        }
        engine[player: player]?.state.statistics[PlayerStatistic.chase] = name
    }
}
