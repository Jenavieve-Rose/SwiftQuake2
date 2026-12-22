// SPDX-License-Identifier: GPL-2.0-or-later
// COM_Parse of id's game/q_shared.c.

/// Splits a text into words, as id's code reads commands, entities and scripts (`COM_Parse`).
///
/// Spaces and control characters separate words, quotation marks hold a word with spaces together, and `//` at the
/// start of a word begins a comment that ends with the line.
///
/// ```swift
/// var parser = TextParser(#"{ "classname" "worldspawn" }"#)
/// while let token = parser.next() { print(token) }
/// ```
public struct TextParser: Sendable {
    /// The length at which a word is too long, with room for C's zero (`MAX_TOKEN_CHARS` of `q_shared.h`).
    public static let maximumTokenLength = 128

    /// The text's bytes, up to the first zero.
    private let bytes: ArraySlice<UInt8>

    /// The position of the first byte that hasn't been read.
    public private(set) var position: Int

    /// A Boolean value that indicates whether the last word began with a quotation mark that nothing closed.
    public private(set) var hasUnclosedQuote = false

    /// Creates a parser at the start of a text.
    ///
    /// - Parameter text: The text.
    public init(_ text: String) {
        self.init(bytes: text.latin1Bytes[...])
    }

    /// Creates a parser at the start of some bytes.
    ///
    /// - Parameter bytes: The text. A zero ends it, as in C.
    public init(bytes: ArraySlice<UInt8>) {
        self.bytes = bytes.prefix { $0 != 0 }
        position = bytes.startIndex
    }

    /// The text that hasn't been read.
    ///
    /// - Complexity: O(1).
    public var rest: ArraySlice<UInt8> {
        bytes[position...]
    }

    /// Returns the next word and moves past it.
    ///
    /// A quoted word keeps its first 127 characters. id's code wrote one byte too many there (bug B-1.1). An
    /// unquoted word of 128 characters or more comes back empty, as in id's code.
    ///
    /// - Returns: The word without its quotation marks, or `nil` at the end of the text.
    public mutating func next() -> String? {
        skipSpaceAndComments()
        guard position < bytes.endIndex else { return nil }
        if bytes[position] == UInt8(ascii: "\"") {
            let word = bytes[(position + 1)...].prefix { $0 != UInt8(ascii: "\"") }
            hasUnclosedQuote = word.endIndex == bytes.endIndex
            position = min(word.endIndex + 1, bytes.endIndex)
            return String(latin1: word.prefix(Self.maximumTokenLength - 1))
        }
        let word = rest.prefix { !$0.isWordSeparator }
        position = word.endIndex
        return word.count < Self.maximumTokenLength ? String(latin1: word) : ""
    }

    /// Moves to the start of the next word, past any comments in front of it.
    private mutating func skipSpaceAndComments() {
        while true {
            position = rest.firstIndex { !$0.isWordSeparator } ?? bytes.endIndex
            guard rest.starts(with: "//".utf8) else { return }
            position = rest.firstIndex(of: UInt8(ascii: "\n")) ?? bytes.endIndex
        }
    }
}
