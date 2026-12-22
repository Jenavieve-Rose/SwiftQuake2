// SPDX-License-Identifier: GPL-2.0-or-later
// key_lines, edit_line and history_line of id's client/keys.c.
import Quake2Foundation

/// The line that the player types into the console, and the lines typed before it.
///
/// The lines form a ring, as in id's code: the oldest is overwritten when a new one starts.
///
/// ```swift
/// for byte in "map base1".utf8 { editor.insert(byte) }
/// let command = editor.enter()
/// ```
public struct ConsoleLineEditor: Sendable, Hashable {
    /// The number of lines in the ring, with the one being typed (`key_lines`).
    public static let lineCount = 32

    /// The largest number of characters after the prompt. id's 256 bytes also hold the prompt and a zero
    /// (`MAXCMDLINE`).
    public static let maximumLength = 254

    /// The lines without their prompts.
    private var lines = Array(repeating: TypedLine(maximumLength: maximumLength), count: lineCount)

    /// The position of the line being typed.
    private var editIndex = 0

    /// The position of the line that was last brought back.
    private var historyIndex = 0

    /// Creates an editor with no history.
    init() {}

    /// The line being typed, without the prompt.
    ///
    /// - Complexity: O(*n*), where *n* is the length of the line.
    public var text: String {
        lines[editIndex].text
    }

    /// Adds a character at the end of the line, unless it is full.
    ///
    /// - Parameter byte: The character.
    mutating func insert(_ byte: UInt8) {
        lines[editIndex].append(byte)
    }

    /// Adds as much of a text as fits.
    ///
    /// - Parameter text: The text.
    mutating func insert(contentsOf text: some Sequence<UInt8>) {
        lines[editIndex].append(contentsOf: text)
    }

    /// Removes the last character, if there is one.
    mutating func deleteBackward() {
        lines[editIndex].removeLast()
    }

    /// Replaces the line.
    ///
    /// - Parameter text: The new text.
    mutating func replace(with text: String) {
        lines[editIndex].replace(with: text.latin1Bytes)
    }

    /// Ends the line and starts an empty one.
    ///
    /// - Returns: The line that was typed.
    mutating func enter() -> String {
        defer {
            editIndex = (editIndex + 1) % Self.lineCount
            historyIndex = editIndex
            lines[editIndex].replace(with: [])
        }
        return text
    }

    /// Brings back the line before, and stays at the oldest.
    mutating func recallOlder() {
        repeat {
            historyIndex = (historyIndex + Self.lineCount - 1) % Self.lineCount
        } while historyIndex != editIndex && lines[historyIndex].bytes.isEmpty
        if historyIndex == editIndex { historyIndex = (editIndex + 1) % Self.lineCount }
        lines[editIndex] = lines[historyIndex]
    }

    /// Brings back the line after, or an empty one past the newest.
    mutating func recallNewer() {
        guard historyIndex != editIndex else { return }
        repeat {
            historyIndex = (historyIndex + 1) % Self.lineCount
        } while historyIndex != editIndex && lines[historyIndex].bytes.isEmpty
        if historyIndex == editIndex {
            lines[editIndex].replace(with: [])
        } else {
            lines[editIndex] = lines[historyIndex]
        }
    }
}
