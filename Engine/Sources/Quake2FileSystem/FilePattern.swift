// SPDX-License-Identifier: GPL-2.0-or-later
// glob_match of id's linux/glob.c.
import Quake2Foundation

/// A pattern for the names of files, such as `*.pcx`.
///
/// `*` stands for any number of characters, `?` for one, `[a-c]` for one of a set, `[!a-c]` for one that isn't in it, and
/// `\` takes the special meaning from what follows. The case of letters doesn't matter, as on Windows; in id's
/// code for Linux it did.
///
/// ```swift
/// FilePattern("*_i.pcx").matches("grunt_i.pcx")  // true
/// ```
public struct FilePattern: Sendable {
    /// The pattern's bytes, in small letters.
    private let pattern: [UInt8]

    /// Creates a pattern.
    ///
    /// - Parameter text: The pattern.
    public init(_ text: String) {
        pattern = text.latin1Bytes.map(\.asciiLowercased)
    }

    /// Returns whether a whole name fits the pattern (`glob_match`).
    ///
    /// id's code tries every place for every star. Going back to the last star is enough, and keeps a pattern with
    /// many stars from taking forever.
    ///
    /// - Parameter name: The name.
    /// - Returns: `true` if it fits. A pattern that ends inside a set or after a `\` fits nothing.
    public func matches(_ name: String) -> Bool {
        let text = name.latin1Bytes.map(\.asciiLowercased)
        var reader = PatternReader(rest: pattern[...])
        var position = 0
        var lastStar: (reader: PatternReader, position: Int)?
        while true {
            if reader.skip("*") {
                lastStar = (reader, position)
                continue
            }
            if reader.rest.isEmpty, position == text.count { return true }
            if position < text.count, reader.matchOne(text[position]) {
                position += 1
                continue
            }
            // The last star takes one character more.
            guard let star = lastStar, star.position < text.count else { return false }
            (reader, position) = (star.reader, star.position + 1)
            lastStar = (star.reader, star.position + 1)
        }
    }
}

/// Reads a pattern from its start, one element at a time.
private struct PatternReader {
    /// What hasn't been read.
    var rest: ArraySlice<UInt8>

    /// Skips a character.
    ///
    /// - Parameter character: The character.
    /// - Returns: `false` if another one is next.
    mutating func skip(_ character: Unicode.Scalar) -> Bool {
        guard rest.first == UInt8(ascii: character) else { return false }
        rest.removeFirst()
        return true
    }

    /// Reads one element and compares it with a character.
    ///
    /// - Parameter byte: The character.
    /// - Returns: `false` if they differ or the pattern ends.
    mutating func matchOne(_ byte: UInt8) -> Bool {
        if skip("?") { return true }
        if skip("[") { return matchSet(byte) }
        _ = skip("\\")
        return rest.popFirst() == byte
    }

    /// Reads a set, after its opening bracket, and looks for a character in it.
    ///
    /// - Parameter byte: The character.
    /// - Returns: Whether the set allows it; `false` if the set has no end.
    private mutating func matchSet(_ byte: UInt8) -> Bool {
        let isInverted = skip("!") || skip("^")
        var isFound = false
        var isFirst = true
        // A bracket that comes first is one of the characters.
        while isFirst || !skip("]") {
            isFirst = false
            guard let first = nextInSet() else { return false }
            var last = first
            if rest.first == UInt8(ascii: "-"), rest.dropFirst().first != UInt8(ascii: "]") {
                rest.removeFirst()
                guard let end = nextInSet() else { return false }
                last = end
            }
            if first <= byte, byte <= last { isFound = true }
        }
        return isFound != isInverted
    }

    /// Reads a character of a set.
    ///
    /// - Returns: The character, without the `\` in front of it, or `nil` if the pattern ends.
    private mutating func nextInSet() -> UInt8? {
        _ = skip("\\")
        return rest.popFirst()
    }
}
