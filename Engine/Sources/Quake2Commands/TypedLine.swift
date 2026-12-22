// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation

/// A line of text that the player is typing, with a limit on its length.
///
/// ```swift
/// var chat = TypedLine(maximumLength: 255)
/// chat.append(UInt8(ascii: "g"))
/// ```
public struct TypedLine: Sendable, Hashable {
    /// The largest number of characters.
    let maximumLength: Int

    /// The characters.
    private(set) var bytes: [UInt8] = []

    /// Creates an empty line.
    ///
    /// - Parameter maximumLength: The largest number of characters.
    init(maximumLength: Int) {
        self.maximumLength = maximumLength
    }

    /// The line as text.
    ///
    /// - Complexity: O(*n*), where *n* is the length of the line.
    public var text: String {
        String(latin1: bytes)
    }

    /// Adds a character at the end, unless the line is full.
    ///
    /// - Parameter byte: The character.
    mutating func append(_ byte: UInt8) {
        if bytes.count < maximumLength { bytes.append(byte) }
    }

    /// Adds as much of a text as fits.
    ///
    /// - Parameter text: The text.
    mutating func append(contentsOf text: some Sequence<UInt8>) {
        bytes.append(contentsOf: text.prefix(maximumLength - bytes.count))
    }

    /// Removes the last character, if there is one.
    mutating func removeLast() {
        _ = bytes.popLast()
    }

    /// Replaces the whole line.
    ///
    /// - Parameter text: The new text, of which as much is kept as fits.
    mutating func replace(with text: some Sequence<UInt8>) {
        bytes = Array(text.prefix(maximumLength))
    }
}
