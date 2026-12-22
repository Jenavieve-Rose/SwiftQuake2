// SPDX-License-Identifier: GPL-2.0-or-later
// The tables consolekeys, menubound and keyshift that Key_Init of id's client/keys.c fills.
import Quake2Foundation

extension KeyCode {
    /// The characters that Shift gives on a US keyboard, apart from capital letters.
    private static let shifted = Dictionary(
        uniqueKeysWithValues: zip("1234567890-=,./;'[]`\\".utf8, "!@#$%^&*()_+<>?:\"{}~|".utf8))

    /// The keys without a character that the console takes for itself.
    private static let editingKeys: Set<KeyCode> = [
        .enter, .tab, .leftArrow, .rightArrow, .upArrow, .downArrow, .backspace, .home, .end, .pageUp, .pageDown,
        .shift, .insert,
    ]

    /// The keys that repeat while they are held down.
    private static let repeatingKeys: Set<KeyCode> = [
        .backspace, .pause, .pageUp, .keypad9, .pageDown, .keypad3,
    ]

    /// What the keys of the keypad type into the console.
    private static let keypadCharacters: [KeyCode: UInt8] = [
        .keypad0: UInt8(ascii: "0"), .keypad1: UInt8(ascii: "1"), .keypad2: UInt8(ascii: "2"),
        .keypad3: UInt8(ascii: "3"), .keypad4: UInt8(ascii: "4"), .keypad5: UInt8(ascii: "5"),
        .keypad6: UInt8(ascii: "6"), .keypad7: UInt8(ascii: "7"), .keypad8: UInt8(ascii: "8"),
        .keypad9: UInt8(ascii: "9"), .keypadPoint: UInt8(ascii: "."), .keypadSlash: UInt8(ascii: "/"),
        .keypadMinus: UInt8(ascii: "-"), .keypadPlus: UInt8(ascii: "+"),
    ]

    /// A Boolean value that indicates whether the key opens the console, whatever it is bound to.
    var isConsoleToggle: Bool {
        self == KeyCode(ascii: "`") || self == KeyCode(ascii: "~")
    }

    /// A Boolean value that indicates whether the console takes the key, so that its binding rests (`consolekeys`).
    var isConsoleKey: Bool {
        let isCharacter = (32..<128).contains(rawValue) && !isConsoleToggle
        return isCharacter || Self.editingKeys.contains(self) || self == .keypadEnter
            || Self.keypadCharacters[self] != nil
    }

    /// A Boolean value that indicates whether the key's binding works in the menu as well (`menubound`).
    var worksInMenu: Bool {
        self == .escape || (KeyCode.f1.rawValue...KeyCode.f12.rawValue).contains(rawValue)
    }

    /// A Boolean value that indicates whether the key counts again while it is held down.
    var repeats: Bool {
        Self.repeatingKeys.contains(self)
    }

    /// A Boolean value that indicates whether the player is told when the key has no binding.
    var warnsWhenUnbound: Bool {
        rawValue >= KeyCode.mouse1.rawValue
    }

    /// The key that Shift makes of this one, or the same key (`keyshift`).
    var withShift: KeyCode {
        if (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(rawValue) { return KeyCode(rawValue: rawValue - 32) }
        return Self.shifted[rawValue].map { KeyCode(rawValue: $0) } ?? self
    }

    /// The key as the console sees it, with those of the keypad as the characters printed on them.
    var asConsoleKey: KeyCode {
        Self.keypadCharacters[self].map { KeyCode(rawValue: $0) } ?? self
    }
}
