// SPDX-License-Identifier: GPL-2.0-or-later
// Key_Event and Key_ClearStates of id's client/keys.c.
public import Quake2Foundation

/// Turns the keys, mouse buttons and the wheel into commands, console text and menu keys.
///
/// A key whose binding starts with `+` gives a command when it goes down and one with `-` when it comes up. Both carry
/// the key's number and the time, so the client can tell two keys with the same binding apart.
///
/// ```swift
/// for action in keyboard.handle(.mouse1, isDown: true, time: now, context: context) { perform(action) }
/// ```
public struct Keyboard: Sendable {
    /// The number of keys that id's code has room for.
    private static let keyCount = 256

    /// The largest number of characters in a chat message (`chat_buffer`, less its zero).
    private static let maximumChatLength = 255

    /// The commands of the keys.
    public var bindings = KeyBindings()

    /// Where the keys go.
    public var destination = KeyDestination.game

    /// A Boolean value that indicates whether the chat message is for the player's team only (`chat_team`).
    public var isTeamChat = false

    /// The console's line and its history.
    public internal(set) var console = ConsoleLineEditor()

    /// The chat message.
    public internal(set) var chat = TypedLine(maximumLength: maximumChatLength)

    /// How many keys are down, which the server sees as the button for any key (`anykeydown`).
    public private(set) var heldKeyCount = 0

    /// How often each key has gone down since it last came up (`key_repeats`).
    private var repeatCounts = Array(repeating: 0, count: keyCount)

    /// Whether each key is down (`keydown`).
    private var isHeld = Array(repeating: false, count: keyCount)

    /// A Boolean value that indicates whether a Shift key is down.
    private var isShiftDown = false

    /// Creates a keyboard without bindings.
    public init() {}

    /// Returns whether a key is down.
    ///
    /// - Parameter key: The key.
    /// - Returns: `true` if the key went down and hasn't come up.
    public func isDown(_ key: KeyCode) -> Bool {
        isHeld[Int(key.rawValue)]
    }

    /// Handles a key that went down or came up (`Key_Event`).
    ///
    /// - Parameters:
    ///   - key: The key. A letter is the small one, whatever Shift does.
    ///   - isDown: Whether the key went down.
    ///   - time: When it did, in milliseconds.
    ///   - context: The state of the client.
    /// - Returns: What to do, in order.
    public mutating func handle(
        _ key: KeyCode, isDown: Bool, time: UInt32, context: KeyboardContext
    ) -> [KeyboardAction] {
        let index = Int(key.rawValue)
        var actions: [KeyboardAction] = []
        repeatCounts[index] = isDown ? repeatCounts[index] + 1 : 0
        if isDown {
            guard key.repeats || repeatCounts[index] == 1 else { return [] }
            if key.warnsWhenUnbound, bindings[key] == nil {
                actions.append(.print("\(key.name) is unbound, hit F4 to set.\n"))
            }
        }
        if key == .shift { isShiftDown = isDown }

        // The console and the menu have keys of their own, so that no binding can lock the player out.
        if key.isConsoleToggle { return isDown ? actions + [.toggleConsole] : actions }
        if key == .escape || (context.isDemoLoop && destination != .menu) {
            return isDown ? actions + escape(context) : actions
        }

        isHeld[index] = isDown
        if isDown {
            if repeatCounts[index] == 1 { heldKeyCount += 1 }
            return actions + press(key, time: time, context: context)
        }
        heldKeyCount = max(0, heldKeyCount - 1)
        return actions + release(key, time: time)
    }

    /// Lets go of every key, because the window lost the keyboard or the map changes (`Key_ClearStates`).
    ///
    /// - Parameter context: The state of the client.
    /// - Returns: What to do, in order.
    public mutating func releaseAll(context: KeyboardContext) -> [KeyboardAction] {
        heldKeyCount = 0
        var actions: [KeyboardAction] = []
        for number in UInt8.min...UInt8.max where isHeld[Int(number)] || repeatCounts[Int(number)] > 0 {
            actions += handle(KeyCode(rawValue: number), isDown: false, time: 0, context: context)
            isHeld[Int(number)] = false
        }
        return actions
    }

    /// Handles the Escape key, or any key during the demos of the title screen.
    ///
    /// - Parameter context: The state of the client.
    /// - Returns: What to do.
    private mutating func escape(_ context: KeyboardContext) -> [KeyboardAction] {
        if context.showsLayout, destination == .game { return [.execute("cmd putaway\n")] }
        switch destination {
        case .message: return typeIntoChat(.escape)
        case .menu: return [.menuKey(.escape)]
        case .game, .console: return [.openMainMenu]
        }
    }

    /// Handles a key that went down.
    ///
    /// - Parameters:
    ///   - key: The key.
    ///   - time: When it went down.
    ///   - context: The state of the client.
    /// - Returns: What to do.
    private mutating func press(_ key: KeyCode, time: UInt32, context: KeyboardContext) -> [KeyboardAction] {
        let usesBinding =
            switch destination {
            case .menu: key.worksInMenu
            case .console: !key.isConsoleKey
            case .game: context.connection == .active || !key.isConsoleKey
            case .message: false
            }
        if usesBinding {
            guard let command = bindings[key] else { return [] }
            return [.execute(command.hasPrefix("+") ? "\(command) \(Self.parameters(key, time))\n" : command + "\n")]
        }
        let typed = isShiftDown ? key.withShift : key
        switch destination {
        case .message: return typeIntoChat(typed)
        case .menu: return [.menuKey(typed)]
        case .game, .console: return typeIntoConsole(typed, context: context)
        }
    }

    /// Handles a key that came up: a button command ends, even while the console is open.
    ///
    /// The binding of the key with Shift ends as well, since Shift may have come up first.
    ///
    /// - Parameters:
    ///   - key: The key.
    ///   - time: When it came up.
    /// - Returns: What to do.
    private func release(_ key: KeyCode, time: UInt32) -> [KeyboardAction] {
        let keys = key.withShift == key ? [key] : [key, key.withShift]
        return keys.compactMap { candidate in
            guard let command = bindings[candidate], command.hasPrefix("+") else { return nil }
            return .execute("-\(command.dropFirst()) \(Self.parameters(key, time))\n")
        }
    }

    /// Returns what a button command carries after its name.
    ///
    /// - Parameters:
    ///   - key: The key.
    ///   - time: When it moved. id's code writes it as a signed number.
    /// - Returns: The key's number and the time.
    private static func parameters(_ key: KeyCode, _ time: UInt32) -> String {
        "\(key.rawValue) \(Int32(bitPattern: time))"
    }
}
