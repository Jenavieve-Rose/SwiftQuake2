// SPDX-License-Identifier: GPL-2.0-or-later
// STAT_ of id's game/q_shared.h.

/// The places of the statistics on a player's screen (`STAT_`).
///
/// The server sends them in `PlayerState.statistics`, and the layout of the status bar says where each is drawn.
///
/// ```swift
/// engine[player: player]?.state.statistics[PlayerStatistic.health] = 100
/// ```
enum PlayerStatistic {
    /// The picture beside the health (`STAT_HEALTH_ICON`).
    static let healthIcon = 0

    /// The health (`STAT_HEALTH`).
    static let health = 1

    /// The picture of the ammunition in use (`STAT_AMMO_ICON`).
    static let ammunitionIcon = 2

    /// How much of it there is (`STAT_AMMO`).
    static let ammunition = 3

    /// The picture of the armour (`STAT_ARMOR_ICON`).
    static let armorIcon = 4

    /// How much armour there is, or how many cells for the power armour (`STAT_ARMOR`).
    static let armor = 5

    /// The picture of the item that the player has chosen (`STAT_SELECTED_ICON`).
    static let selectedIcon = 6

    /// The picture of the last item picked up (`STAT_PICKUP_ICON`).
    static let pickUpIcon = 7

    /// The name of the last item picked up (`STAT_PICKUP_STRING`).
    static let pickUpName = 8

    /// The picture of the power-up that works (`STAT_TIMER_ICON`).
    static let timerIcon = 9

    /// How many seconds it still works (`STAT_TIMER`).
    static let timer = 10

    /// The picture of the help computer, or of the weapon if it isn't drawn (`STAT_HELPICON`).
    static let helpIcon = 11

    /// The item that the player has chosen (`STAT_SELECTED_ITEM`).
    static let selectedItem = 12

    /// What covers the screen: 1 for a layout, 2 for the inventory (`STAT_LAYOUTS`).
    static let layouts = 13

    /// The player's frags (`STAT_FRAGS`).
    static let frags = 14

    /// Which numbers flash: 1 for the health, 2 for the armour (`STAT_FLASHES`).
    static let flashes = 15

    /// The text with the name of the player who is followed (`STAT_CHASE`).
    static let chase = 16

    /// Whether the player only watches (`STAT_SPECTATOR`).
    static let spectator = 17
}
