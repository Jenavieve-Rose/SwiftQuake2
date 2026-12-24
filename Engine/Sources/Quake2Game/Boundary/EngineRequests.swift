// SPDX-License-Identifier: GPL-2.0-or-later
// The arguments of the functions in game_import_t, and gclient_s, of id's game/game.h and q_shared.h.
public import Quake2Collision
public import Quake2Foundation
public import Quake2Networking

/// The part of a player that the game and the server both use (`gclient_s`).
///
/// ```swift
/// engine[player: player] = SharedPlayer()
/// engine[player: player]?.state.fieldOfView = 90
/// ```
public struct SharedPlayer: Sendable, Hashable, Codable {
    /// What the player's machine is told of the player.
    public var state = PlayerState()

    /// How long an answer of the player's machine takes, in milliseconds.
    ///
    /// The server fills it in.
    public var ping: Int32 = 0

    /// Creates a player with nothing set.
    public init() {}
}

/// The kinds of entity that the world keeps apart (`AREA_SOLID` and `AREA_TRIGGERS`).
///
/// ```swift
/// let items = engine.entities(in: box, of: .trigger, limit: 1024)
/// ```
public enum AreaKind: Sendable {
    /// Those that stop things.
    case solid

    /// Those that only notice what is inside them.
    case trigger
}

/// Whom a message concerns (`multicast_t`).
///
/// ```swift
/// engine.send(.temporaryEntity(explosion), to: .withinSight(of: origin), isReliable: false)
/// ```
public enum Audience: Sendable, Hashable {
    /// Every player (`MULTICAST_ALL`).
    case everyone

    /// The players who can hear something at a point (`MULTICAST_PHS`).
    case withinHearing(of: SIMD3<Float>)

    /// The players who can see something at a point (`MULTICAST_PVS`).
    case withinSight(of: SIMD3<Float>)
}

/// One move of a player (`pmove_t` as the game fills it in).
///
/// ```swift
/// let result = engine.run(PlayerMove(of: player, from: state, by: command))
/// ```
public struct PlayerMove: Sendable {
    /// The player's entity, which the move passes through.
    public var player: EntityNumber

    /// Where the player is, and how fast.
    public var state: MovementState

    /// The keys, the view and how long they lasted.
    public var command: UserCommand

    /// A Boolean value that indicates whether the game has moved the player since the last command (`snapinitial`).
    public var wasMoved: Bool

    /// What stops the player.
    public var mask: Contents

    /// Creates a move.
    ///
    /// - Parameters:
    ///   - player: The player's entity.
    ///   - state: Where the player is, and how fast.
    ///   - command: The keys, the view and how long they lasted.
    ///   - wasMoved: `true` if the game has moved the player since the last command.
    ///   - mask: What stops the player. The dead pass through monsters.
    public init(
        of player: EntityNumber, from state: MovementState, by command: UserCommand, wasMoved: Bool = false,
        mask: Contents = .playerSolidMask
    ) {
        self.player = player
        self.state = state
        self.command = command
        self.wasMoved = wasMoved
        self.mask = mask
    }
}
