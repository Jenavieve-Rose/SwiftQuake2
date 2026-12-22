// SPDX-License-Identifier: GPL-2.0-or-later
// Cmd_TokenizeString, Cmd_Argv and Cmd_Args of id's qcommon/cmd.c.
import Quake2Foundation

/// One command, split into words (`Cmd_TokenizeString`).
///
/// The splitting replaces no `$name`. The interpreter does that first for the player's own commands; a server that
/// splits a player's text never does (bug B-1.3).
///
/// ```swift
/// let line = CommandLine(#"say "hello there" friend"#)
/// line.name          // "say"
/// line.arguments[1]  // "hello there"
/// line.argumentText  // #""hello there" friend"#
/// ```
public struct CommandLine: Sendable, Hashable {
    /// The largest number of words that a command keeps (`MAX_STRING_TOKENS` of `q_shared.h`).
    public static let maximumArgumentCount = 80

    /// The words, the command's name included (`Cmd_Argv`).
    public let arguments: [String]

    /// Everything after the name as it was typed, without the spaces at the end (`Cmd_Args`).
    public let argumentText: String

    /// Splits a text into a command.
    ///
    /// - Parameter text: The text. A new line outside quotation marks ends the command.
    public init(_ text: String) {
        self.init(bytes: text.latin1Bytes[...])
    }

    /// Splits some bytes into a command.
    ///
    /// - Parameter bytes: The text.
    public init(bytes: ArraySlice<UInt8>) {
        var words: [String] = []
        var remainder = ""
        var parser = TextParser(bytes: bytes)
        while let start = parser.rest.firstIndex(where: { !$0.isWordSeparator || $0 == UInt8(ascii: "\n") }),
            parser.rest[start] != UInt8(ascii: "\n")
        {
            if words.count == 1 { remainder = Self.trimmed(parser.rest[start...]) }
            guard let word = parser.next() else { break }
            if words.count < Self.maximumArgumentCount { words.append(word) }
        }
        arguments = words
        argumentText = remainder
    }

    /// Creates the command `cmd`, which sends another one to the server.
    ///
    /// - Parameters:
    ///   - line: The command to send.
    ///   - bytes: The text that it was split from.
    init(forwarding line: CommandLine, bytes: ArraySlice<UInt8>) {
        arguments = Array((["cmd"] + line.arguments).prefix(Self.maximumArgumentCount))
        argumentText = Self.trimmed(bytes.drop(while: \.isWordSeparator))
    }

    /// The first word, or an empty string if the line has none.
    public var name: String {
        self[0]
    }

    /// Returns a word, or an empty string if the command doesn't have so many (`Cmd_Argv`).
    ///
    /// - Parameter index: The word's position; the name is 0.
    public subscript(index: Int) -> String {
        arguments.indices.contains(index) ? arguments[index] : ""
    }

    /// Returns the words from a position on, with one space between them.
    ///
    /// - Parameter index: The position of the first word.
    /// - Returns: The words as one text.
    func joinedArguments(from index: Int) -> String {
        arguments.dropFirst(index).joined(separator: " ")
    }

    /// Returns a text without the spaces and control characters at its end.
    ///
    /// - Parameter bytes: The text.
    /// - Returns: The text up to its last visible character.
    private static func trimmed(_ bytes: ArraySlice<UInt8>) -> String {
        let end = bytes.lastIndex { !$0.isWordSeparator }.map { $0 + 1 } ?? bytes.startIndex
        return String(latin1: bytes[..<end])
    }
}
