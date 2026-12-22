// SPDX-License-Identifier: GPL-2.0-or-later
// Key_Console, Key_Message and CompleteCommand of id's client/keys.c.
import Quake2Foundation

/// The number of lines that Page Up and Page Down scroll.
private let scrollStep = 2

extension Keyboard {
    /// Adds the text on the clipboard to the console's line, up to its first line end.
    ///
    /// - Parameter text: The clipboard's text. What typing wouldn't allow is left out; id's code wrote past the end of
    ///   the line (bug B-1.16).
    public mutating func paste(_ text: String) {
        let lineEnds = "\n\r\u{8}".utf8
        let line = text.latin1Bytes.drop { lineEnds.contains($0) }.prefix { !lineEnds.contains($0) && $0 != 0 }
        console.insert(contentsOf: line)
    }

    /// Replaces the console's line with a completed command (`CompleteCommand`).
    ///
    /// - Parameter name: The whole name, or `nil` if nothing begins with what was typed.
    public mutating func complete(with name: String?) {
        if let name { console.replace(with: "/\(name) ") }
    }

    /// Handles a key for the console (`Key_Console`).
    ///
    /// - Parameters:
    ///   - pressed: The key, with Shift taken into account.
    ///   - context: The state of the client.
    /// - Returns: What to do.
    mutating func typeIntoConsole(_ pressed: KeyCode, context: KeyboardContext) -> [KeyboardAction] {
        let key = pressed.asConsoleKey
        if isDown(.control), let actions = handleControlKey(key) { return actions }
        switch key {
        case .insert where isDown(.shift): return [.paste]
        case .enter, .keypadEnter: return enter(context)
        case .tab: return [.complete(Self.withoutPrefix(console.text))]
        case .backspace, .leftArrow: console.deleteBackward()
        case .upArrow: console.recallOlder()
        case .downArrow: console.recallNewer()
        case .pageUp: return [.scroll(.back(scrollStep))]
        case .pageDown: return [.scroll(.forward(scrollStep))]
        case .home: return [.scroll(.oldest)]
        case .end: return [.scroll(.newest)]
        default: if (32..<127).contains(key.rawValue) { console.insert(key.rawValue) }
        }
        return []
    }

    /// Handles a key for a chat message (`Key_Message`).
    ///
    /// - Parameter key: The key, with Shift taken into account.
    /// - Returns: What to do.
    mutating func typeIntoChat(_ key: KeyCode) -> [KeyboardAction] {
        switch key {
        case .enter, .keypadEnter:
            defer { closeChat() }
            return [.execute("\(isTeamChat ? "say_team" : "say") \"\(chat.text)\"\n")]
        case .escape: closeChat()
        case .backspace: chat.removeLast()
        default: if (32..<127).contains(key.rawValue) { chat.append(key.rawValue) }
        }
        return []
    }

    /// Forgets the chat message and gives the keys back to the game.
    private mutating func closeChat() {
        chat.replace(with: [])
        destination = .game
    }

    /// Handles a key that means something else with Control.
    ///
    /// - Parameter key: The key.
    /// - Returns: What to do, or `nil` if Control makes no difference to the key.
    private mutating func handleControlKey(_ key: KeyCode) -> [KeyboardAction]? {
        switch key {
        case KeyCode(ascii: "v"), KeyCode(ascii: "V"): return [.paste]
        case KeyCode(ascii: "l"): return [.execute("clear\n")]
        case KeyCode(ascii: "h"): console.deleteBackward()
        case KeyCode(ascii: "p"): console.recallOlder()
        case KeyCode(ascii: "n"): console.recallNewer()
        default: return nil
        }
        return []
    }

    /// Runs the console's line.
    ///
    /// - Parameter context: The state of the client.
    /// - Returns: What to do.
    private mutating func enter(_ context: KeyboardContext) -> [KeyboardAction] {
        let line = console.enter()
        let actions: [KeyboardAction] = [.execute(Self.withoutPrefix(line) + "\n"), .print("]\(line)\n")]
        return context.connection == .disconnected ? actions + [.updateScreen] : actions
    }

    /// Returns a console line without the slash or backslash that marks a command.
    ///
    /// - Parameter line: The line.
    /// - Returns: The command.
    private static func withoutPrefix(_ line: String) -> String {
        line.hasPrefix("/") || line.hasPrefix("\\") ? String(line.dropFirst()) : line
    }
}
