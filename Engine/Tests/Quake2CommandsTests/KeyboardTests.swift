// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Testing

@Suite("Keyboard")
struct KeyboardTests {
    /// Types a text into a keyboard, with each key going down and up.
    ///
    /// - Parameters:
    ///   - text: The text, in the characters that the keys type.
    ///   - keyboard: The keyboard.
    /// - Returns: The commands that came out.
    private func type(_ text: String, into keyboard: inout Keyboard) -> String {
        var commands = ""
        for byte in text.latin1Bytes {
            for isDown in [true, false] {
                let key = KeyCode(rawValue: byte)
                for action in keyboard.handle(key, isDown: isDown, time: 0, context: KeyboardContext()) {
                    if case .execute(let text) = action { commands += text }
                }
            }
        }
        return commands
    }

    @Test("B-1.16: a paste is cut to what typing allows")
    func longPaste() {
        var keyboard = Keyboard()
        keyboard.destination = .console
        _ = type("ab", into: &keyboard)
        keyboard.paste(String(repeating: "p", count: 300))
        #expect(keyboard.console.text == "ab" + String(repeating: "p", count: 252))
        _ = type("c", into: &keyboard)
        #expect(keyboard.console.text.count == 254)
    }

    @Test("The console remembers the last 31 lines")
    func history() {
        var keyboard = Keyboard()
        keyboard.destination = .console
        for number in 0..<40 { #expect(type("line \(number)\r", into: &keyboard) == "line \(number)\n") }
        var recalled: [String] = []
        for _ in 0..<33 {
            _ = keyboard.handle(.upArrow, isDown: true, time: 0, context: KeyboardContext())
            _ = keyboard.handle(.upArrow, isDown: false, time: 0, context: KeyboardContext())
            recalled.append(keyboard.console.text)
        }
        #expect(recalled.prefix(31) == (9..<40).reversed().map { "line \($0)" }[...])
        #expect(recalled.suffix(2) == ["line 9", "line 9"])
    }

    @Test("A chat line holds 255 characters")
    func chatLimit() {
        var keyboard = Keyboard()
        keyboard.destination = .message
        _ = type(String(repeating: "x", count: 300), into: &keyboard)
        #expect(keyboard.chat.text.count == 255)
        #expect(type("\r", into: &keyboard).count == 255 + 7)
        #expect(keyboard.destination == .game)
    }
}

@Suite("Key bindings")
struct KeyBindingsTests {
    @Test("B-1.4: a letter from 128 up can be bound")
    func accentedKey() {
        var bindings = KeyBindings()
        #expect(bindings.perform(.bind, CommandLine("bind \"\u{E9}\" quit")).isEmpty)
        #expect(bindings[KeyCode(rawValue: 0xE9)] == "quit")
    }

    @Test("unbindall leaves nothing for the configuration file")
    func unbindAll() {
        var bindings = KeyBindings()
        bindings[.mouse1] = "+attack"
        #expect(bindings.configurationText == "bind MOUSE1 \"+attack\"\n")
        #expect(bindings.perform(.unbindAll, CommandLine("unbindall")).isEmpty)
        #expect(bindings.configurationText.isEmpty)
    }
}
