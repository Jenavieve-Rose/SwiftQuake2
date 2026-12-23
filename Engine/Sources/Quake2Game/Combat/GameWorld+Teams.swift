// SPDX-License-Identifier: GPL-2.0-or-later
// ClientTeam and OnSameTeam of id's game/g_cmds.c.
import Quake2Networking

extension GameWorld {
    /// Returns whether two entities are in the same team of a deathmatch (`OnSameTeam`).
    ///
    /// Everything that isn't a player is in one team, as in id's game.
    ///
    /// - Parameters:
    ///   - first: One entity.
    ///   - second: The other.
    ///   - rules: The rules, which say whether the players' models or their skins make the teams.
    /// - Returns: `false` if there are no teams.
    func areInSameTeam(_ first: EntityNumber, _ second: EntityNumber, by rules: DeathmatchRules) -> Bool {
        guard !rules.isDisjoint(with: [.modelTeams, .skinTeams]) else { return false }
        return team(of: first, by: rules) == team(of: second, by: rules)
    }

    /// Returns the name of an entity's team (`ClientTeam`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - rules: The rules.
    /// - Returns: The first or the second part of the player's `model/skin`, or a text without letters.
    private func team(of number: EntityNumber, by rules: DeathmatchRules) -> Substring {
        guard let skin = self[player: number]?.skin, let slash = skin.firstIndex(of: "/") else { return "" }
        return rules.contains(.modelTeams) ? skin[..<slash] : skin[slash...].dropFirst()
    }
}
