// SPDX-License-Identifier: GPL-2.0-or-later
// Checks that id's ReadField and ReadEdict of game/g_save.c didn't make (bug B-9.19).
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Returns whether the players of a saved game can be put back.
    ///
    /// Decoding has checked every value by itself. What is left are the lists, which have to have their lengths, and
    /// the numbers of items, which have to be in the game's catalogue.
    ///
    /// - Parameters:
    ///   - saved: The state.
    ///   - playerCount: How many players there have to be.
    /// - Returns: `true` if it can.
    func accepts(_ saved: SavedSession, playerCount: Int) -> Bool {
        let session = saved.session
        guard session.maximumPlayers == playerCount,
            session.maximumPlayers + Self.bodyCount + 1...MessageLimits.entityCount ~= session.maximumEntities,
            saved.players.count == session.maximumPlayers, saved.sharedPlayers.count == session.maximumPlayers
        else { return false }
        return saved.players.allSatisfy { player in
            accepts(player.belongings) && accepts(player.visit.respawnBelongings)
                && isItem(player.weaponry.nextWeapon) && isItem(player.weaponry.ammunition)
        }
    }

    /// Returns whether a level can be put back.
    ///
    /// - Parameters:
    ///   - saved: The level.
    ///   - session: What all levels share, which says how many entities there may be.
    /// - Returns: `true` if it can.
    func accepts(_ saved: SavedLevel, with session: SessionState) -> Bool {
        let count = saved.generations.count
        let numbers = saved.entities.map(\.number.index)
        let used = Set(numbers)
        let trail = saved.level.trail
        guard session.maximumPlayers + 1...session.maximumEntities ~= count, saved.freeTimes.count == count,
            numbers.first == 0, zip(numbers, numbers.dropFirst()).allSatisfy({ $0 < $1 }), used.contains(0),
            (numbers.last ?? 0) < count, saved.entities.allSatisfy({ $0.shared.isInUse && isItem($0.own.item) }),
            Set(saved.links).count == saved.links.count, saved.links.allSatisfy({ used.contains($0.index) }),
            0..<Self.bodyCount ~= saved.level.nextBody,
            saved.level.exitMap?.isMapCommand ?? true,
            trail.marks.isEmpty ? trail.head == 0 : trail.marks.indices.contains(trail.head)
        else { return false }
        return saved.leftovers.painCount >= 0 && saved.leftovers.deathCount >= 0
    }

    /// Returns whether a player can have these belongings.
    ///
    /// - Parameter belongings: The belongings.
    /// - Returns: `true` if the list has its length and every item exists.
    private func accepts(_ belongings: Belongings) -> Bool {
        belongings.inventory.count == Belongings().inventory.count && isItem(belongings.selectedItem)
            && isItem(belongings.weapon) && isItem(belongings.lastWeapon)
    }

    /// Returns whether an item is in the catalogue.
    ///
    /// - Parameter item: The item, or `nil` for none.
    /// - Returns: `true` if it is, or if there is none.
    private func isItem(_ item: ItemIndex?) -> Bool {
        item.map { items.indices.contains($0) } ?? true
    }
}
