// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Testing

@Suite("Info strings")
struct InfoStringTests {
    /// Returns an info string with seven long values: 469 characters.
    ///
    /// - Throws: ``InfoStringError`` if a value is refused, which would be a fault.
    private func nearlyFull() throws -> InfoString {
        var info = InfoString()
        for index in 0..<7 {
            try info.set(String(repeating: "v", count: 63), forKey: "k\(index)")
        }
        return info
    }

    @Test("B-1.2: the string stops at 511 characters, which with a zero fill id's 512 bytes")
    func limit() throws {
        var info = try nearlyFull()
        let room = 511 - info.text.utf8.count - 3
        #expect(throws: InfoStringError.full) { try info.set(String(repeating: "w", count: room + 1), forKey: "z") }
        try info.set(String(repeating: "w", count: room), forKey: "z")
        #expect(info.text.utf8.count == 511)
    }

    @Test("B-1.5: a character that turns into a forbidden one is left out")
    func strippedCharacters() throws {
        var info = InfoString()
        try info.set("\u{DC}nal\u{A2}", forKey: "name")
        try info.set("male/grunt", forKey: "sk\u{BB}in")
        #expect(info.text == "\\name\\nal\\skin\\male/grunt")
        #expect(info.isValid)
    }

    @Test("B-1.12: a value that doesn't fit leaves the old one in place")
    func oldValueSurvives() throws {
        var info = InfoString()
        try info.set("old", forKey: "name")
        for index in 0..<7 {
            try info.set(String(repeating: "v", count: 63), forKey: "k\(index)")
        }
        #expect(throws: InfoStringError.full) { try info.set(String(repeating: "n", count: 63), forKey: "name") }
        #expect(info["name"] == "old")
    }

    @Test("Broken text from the network is read as far as it makes sense")
    func brokenText() {
        #expect(InfoString(text: "\\a")["a"] == nil)
        #expect(InfoString(text: "\\a").listing == "a                   MISSING VALUE\n")
        #expect(InfoString(text: "a\\1\\b")["a"] == "1")
        #expect(InfoString(text: "").listing.isEmpty)
    }
}
