// SPDX-License-Identifier: GPL-2.0-or-later
// itemlist, FindItem, FindItemByClassname and GetItemByIndex of id's game/g_items.c.
import Quake2Foundation

/// All items of the game, in the order of their numbers (`itemlist`).
///
/// The numbers are part of what the players' machines are told, so new items come after the others.
///
/// ```swift
/// var items = ItemCatalogue()
/// let ripper = items.append(Item(className: "weapon_boomer", name: "Ionripper", icon: "w_ripper", flags: .weapon))
/// ```
public struct ItemCatalogue: Sendable {
    /// The most items, with the empty first place (`MAX_ITEMS`).
    public static let limit = 256

    /// The items, of which the first has the number 1.
    private var items = armor + weapons + ammunition + powerUps + keys + health

    /// Creates the catalogue of the base game.
    public init() {}

    /// The numbers of all items, in their order.
    public var indices: [ItemIndex] {
        items.indices.map { ItemIndex(rawValue: UInt8($0 + 1)) }
    }

    /// Accesses an item.
    ///
    /// - Parameter index: Its number, which this catalogue gave.
    public subscript(index: ItemIndex) -> Item {
        get { items[Int(index.rawValue) - 1] }
        set { items[Int(index.rawValue) - 1] = newValue }
    }

    /// Adds an item of a mission pack.
    ///
    /// - Parameter item: The item.
    /// - Returns: Its number, or `nil` if the catalogue is full.
    @discardableResult
    public mutating func append(_ item: Item) -> ItemIndex? {
        guard items.count + 1 < Self.limit else { return nil }
        items.append(item)
        return ItemIndex(rawValue: UInt8(items.count))
    }

    /// Returns the number of the item that players know by a name (`FindItem`).
    ///
    /// - Parameter name: The name, in capital or small letters.
    /// - Returns: The number, or `nil` if there is no such item.
    public func index(named name: String) -> ItemIndex? {
        items.firstIndex { $0.name.isEqualIgnoringASCIICase(to: name) }.map { ItemIndex(rawValue: UInt8($0 + 1)) }
    }

    /// Returns the number of the item that maps know by a name (`FindItemByClassname`).
    ///
    /// - Parameter className: The name, in capital or small letters.
    /// - Returns: The number, or `nil` if there is no such item.
    public func index(ofClass className: String) -> ItemIndex? {
        items.firstIndex { $0.className?.isEqualIgnoringASCIICase(to: className) == true }
            .map { ItemIndex(rawValue: UInt8($0 + 1)) }
    }
}
