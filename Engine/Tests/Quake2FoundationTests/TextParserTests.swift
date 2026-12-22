// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Testing

@Suite("Text parser")
struct TextParserTests {
    /// Returns every token of a text.
    ///
    /// - Parameter text: The text to parse.
    /// - Returns: The tokens in order.
    private func tokens(_ text: String) -> [String] {
        var parser = TextParser(text)
        var result: [String] = []
        while let token = parser.next() { result.append(token) }
        return result
    }

    @Test("B-1.1: a quoted word that is too long keeps its first 127 characters", arguments: [127, 128, 129, 500])
    func longQuotedWord(length: Int) {
        let word = String(repeating: "a", count: length)
        #expect(tokens("\"\(word)\" next") == [String(repeating: "a", count: 127), "next"])
    }

    @Test("B-1.14: a letter from 128 up is part of a word, quoted or not")
    func accentedWord() {
        #expect(tokens("caf\u{E9} \"caf\u{E9}\" \u{A0}x") == ["caf\u{E9}", "caf\u{E9}", "\u{A0}x"])
    }

    @Test("A quote that never closes takes the rest, and the parser stops there")
    func unclosedQuote() {
        #expect(tokens("one \"two three") == ["one", "two three"])
        #expect(tokens("\"") == [""])
    }

    @Test("The text ends at a zero byte, as a C string does")
    func zeroByte() {
        #expect(tokens("one two\u{0}three") == ["one", "two"])
    }
}
