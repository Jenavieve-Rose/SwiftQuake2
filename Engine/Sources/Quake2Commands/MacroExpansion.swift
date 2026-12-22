// SPDX-License-Identifier: GPL-2.0-or-later
// Cmd_MacroExpandString of id's qcommon/cmd.c.
import Quake2Foundation

/// Replaces each `$name` in a command with the value of that console variable (`Cmd_MacroExpandString`).
///
/// ```swift
/// try MacroExpansion.expand("hand $old_hand".utf8.map { $0 }[...]) { variables.macroValue(named: $0) }
/// ```
public enum MacroExpansion {
    /// The length at which a line is too long, with room for C's zero (`MAX_STRING_CHARS` of `q_shared.h`).
    public static let maximumLineLength = 1024

    /// The number of replacements that means a value holds its own name.
    private static let maximumCount = 100

    /// Returns a line with its macros replaced.
    ///
    /// A macro inside quotation marks stays as it is. A value can hold another macro, which is replaced as well.
    ///
    /// - Parameters:
    ///   - line: The line's bytes.
    ///   - value: Returns the text of a variable, or an empty one if there is no such variable.
    /// - Returns: The new line.
    /// - Throws: ``MacroExpansionError`` if the line can't be run.
    public static func expand(
        _ line: ArraySlice<UInt8>, value: (String) -> String
    ) throws(MacroExpansionError) -> [UInt8] {
        guard line.count < maximumLineLength else { throw .lineTooLong }
        var result = Array(line)
        var index = 0
        var count = 0
        var isInQuotes = false
        var isInComment = false
        while index < result.count {
            if !isInQuotes, result[...].startsComment(at: index) { isInComment = true }
            if result[index] == UInt8(ascii: "\""), !isInComment { isInQuotes.toggle() }
            guard !isInQuotes, result[index] == UInt8(ascii: "$") else {
                index += 1
                continue
            }
            var parser = TextParser(bytes: result[(index + 1)...])
            guard let name = parser.next() else {
                index += 1
                continue
            }
            // id's code read on past the end of the line here (bug B-1.4).
            if parser.hasUnclosedQuote { throw .unmatchedQuote }
            // The same place is looked at again, since the value can start with another macro.
            result.replaceSubrange(index..<parser.position, with: value(name).latin1Bytes)
            guard result.count < maximumLineLength else { throw .expandedLineTooLong }
            count += 1
            if count == maximumCount { throw .loop }
        }
        if isInQuotes { throw .unmatchedQuote }
        return result
    }
}

/// A reason why a command line isn't run.
public enum MacroExpansionError: Error, Hashable, Sendable {
    /// The line has 1,024 characters or more (bug B-0.5).
    case lineTooLong

    /// The line has 1,024 characters or more once its macros are replaced.
    case expandedLineTooLong

    /// A value leads back to its own name.
    case loop

    /// A quotation mark isn't closed.
    case unmatchedQuote

    /// The message that id's code prints, with its line end.
    public var message: String {
        let limit = MacroExpansion.maximumLineLength
        return switch self {
        case .lineTooLong: "Line exceeded \(limit) chars, discarded.\n"
        case .expandedLineTooLong: "Expanded line exceeded \(limit) chars, discarded.\n"
        case .loop: "Macro expansion loop, discarded.\n"
        case .unmatchedQuote: "Line has unmatched quote, discarded.\n"
        }
    }
}
