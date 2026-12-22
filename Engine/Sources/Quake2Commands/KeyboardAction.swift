// SPDX-License-Identifier: GPL-2.0-or-later
// The types that id's client/keys.c shares with the rest of the client.
public import Quake2Foundation

/// Where the keys go (`keydest_t` of `client/client.h`).
public enum KeyDestination: Sendable, Hashable {
    /// The game, through the bindings.
    case game

    /// The console's line.
    case console

    /// The line of a chat message.
    case message

    /// The menu.
    case menu
}

/// What ``Keyboard`` has to know about the client to handle a key.
///
/// ```swift
/// var context = KeyboardContext()
/// context.connection = .active
/// ```
public struct KeyboardContext: Sendable, Hashable {
    /// How far the connection to a server is (`connstate_t`, as far as the keys care).
    public enum Connection: Sendable, Hashable {
        /// There is no connection.
        case disconnected

        /// The connection is being made, or the map is loading.
        case connecting

        /// The player is in the game.
        case active
    }

    /// How far the connection is.
    public var connection = Connection.disconnected

    /// A Boolean value that indicates whether the demos of the title screen are playing (`attractloop`).
    public var isDemoLoop = false

    /// A Boolean value that indicates whether the help computer or the inventory is on the screen.
    public var showsLayout = false

    /// Creates the context of a client that isn't connected.
    public init() {}
}

/// Something that ``Keyboard`` asks its owner to do.
public enum KeyboardAction: Sendable, Hashable {
    /// How the console scrolls.
    public enum Scroll: Sendable, Hashable {
        /// Towards older lines, by so many.
        case back(Int)

        /// Towards newer lines, by so many.
        case forward(Int)

        /// To the oldest line.
        case oldest

        /// To the newest line.
        case newest
    }

    /// Add commands to those that wait.
    case execute(String)

    /// Print a text on the console.
    case print(String)

    /// Open or close the console.
    case toggleConsole

    /// Open the main menu.
    case openMainMenu

    /// Give a key to the menu.
    case menuKey(KeyCode)

    /// Draw a frame at once, since the command that was typed can take a while.
    case updateScreen

    /// Pass the text on the clipboard to ``Keyboard/paste(_:)``.
    case paste

    /// Complete the start of a word, and pass the result to ``Keyboard/complete(with:)``.
    case complete(String)

    /// Scroll the console.
    case scroll(Scroll)
}
