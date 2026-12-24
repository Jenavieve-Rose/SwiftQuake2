// SPDX-License-Identifier: GPL-2.0-or-later
// The functions that id's game stores in the fields pain and die of struct edict_s.

/// What an entity does when it is hurt (`pain`).
///
/// ```swift
/// world[pet].pain = .added(AddedAction(1))
/// ```
public enum PainAction: Sendable, Hashable, Codable {
    /// A player's pain is shown at the end of the frame (`player_pain`).
    case player

    /// A monster feels pain in its own way.
    case monster

    /// An action that a mission pack brings.
    case added(AddedAction)
}

/// What an entity does when its health is used up (`die`).
///
/// ```swift
/// world[barrel].death = .barrel
/// ```
public enum DeathAction: Sendable, Hashable, Codable {
    /// It leaves the game (`gib_die` and `debris_die`).
    case free

    /// A button that is shot is pushed (`button_killed`).
    case button

    /// A door that is shot opens (`door_killed`).
    case door

    /// A secret door that is shot opens (`door_secret_die`).
    case secretDoor

    /// A brush breaks apart (`func_explosive_explode`).
    case explosive

    /// An exploding box goes off a little later (`barrel_delay`).
    case barrel

    /// A player dies (`player_die`).
    case player

    /// A body that a player left behind falls to pieces (`body_die`).
    case body

    /// A dead soldier falls to pieces (`misc_deadsoldier_die`).
    case deadSoldier

    /// A monster dies in its own way.
    case monster

    /// An action that a mission pack brings.
    case added(AddedAction)
}
