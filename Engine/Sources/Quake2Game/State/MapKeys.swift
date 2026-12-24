// SPDX-License-Identifier: GPL-2.0-or-later
// The names among the fields of struct edict_s in id's game/g_local.h.

/// The names by which a map ties its entities to each other, and the texts that it gives them.
///
/// `nil` means that the map says nothing. An empty text is a text, as in id's code.
///
/// ```swift
/// world[button].keys.target = "door1"
/// world[door].keys.name = "door1"
/// ```
public struct MapKeys: Sendable, Hashable, Codable {
    /// The brush model or model file (`model`).
    public var model: String?

    /// The text for whoever sets the entity off (`message`).
    public var message: String?

    /// The name of what it sets off (`target`).
    public var target: String?

    /// Its own name (`targetname`).
    public var name: String?

    /// The name of what it removes when it goes off (`killtarget`).
    public var killTarget: String?

    /// The name that all parts of one door or one group of items have (`team`).
    public var team: String?

    /// The name of what goes off when something passes (`pathtarget`).
    public var pathTarget: String?

    /// The name of what goes off when a monster dies (`deathtarget`).
    public var deathTarget: String?

    /// The name of the place where a monster runs when it fights (`combattarget`).
    public var combatTarget: String?

    /// The map to which an exit leads (`map`).
    public var map: String?

    /// Creates keys of which none is set.
    public init() {}
}
