// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation

/// A script of steps that the reference and the port both run, kept in the test target's `Fixtures` folder.
///
/// `Reference/headless/script.h` describes the format: a step on each line, a word and then its arguments with
/// tabs between them. The reference writes what happened as a capture, and the test runs the same steps on the
/// port and compares its own ``Trace`` with that.
///
/// ```swift
/// for step in try TraceScript(named: "text.script").steps where step.word == "parse" {
///     var parser = TextParser(step[0])
/// }
/// ```
public struct TraceScript: Sendable {
    /// One line of a script.
    public struct Step: Sendable {
        /// The line's number in the file, which starts at 1.
        public let line: Int

        /// The first word, which says what to do.
        public let word: String

        /// The arguments, with their escapes replaced.
        ///
        /// A byte from 128 up is the Unicode scalar of that value.
        public let arguments: [String]

        /// Returns an argument, or an empty string if the line doesn't have it.
        ///
        /// - Parameter index: The argument's position; the first after the word is 0.
        public subscript(index: Int) -> String {
            index < arguments.count ? arguments[index] : ""
        }
    }

    /// The steps, from the first line to the last.
    public let steps: [Step]

    /// Reads a script from the folder beside the test file that asks for it.
    ///
    /// - Parameters:
    ///   - name: The file's name, with its extension.
    ///   - testFile: The path of the calling test file. Leave it out.
    /// - Throws: A Foundation error if the file can't be read.
    public init(named name: String, testFile: String = #filePath) throws {
        let folder = URL(filePath: testFile).deletingLastPathComponent().appending(path: "Fixtures")
        let text = try String(contentsOf: folder.appending(path: name), encoding: .utf8)
        steps = text.split(separator: "\n", omittingEmptySubsequences: false).enumerated().compactMap { index, line in
            guard !line.isEmpty, !line.hasPrefix("#") else { return nil }
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(Self.unescape)
            return Step(line: index + 1, word: fields[0], arguments: Array(fields.dropFirst()))
        }
    }

    /// Returns a field with its escapes replaced.
    ///
    /// - Parameter field: The text between two tabs.
    /// - Returns: The text that the escapes stand for.
    private static func unescape(_ field: Substring) -> String {
        var result = String.UnicodeScalarView()
        var rest = field.unicodeScalars
        while let scalar = rest.popFirst() {
            guard scalar == "\\", let kind = rest.popFirst() else {
                result.append(scalar)
                continue
            }
            switch kind {
            case "n": result.append("\n")
            case "t": result.append("\t")
            case "x":
                let digits = String(rest.prefix(2))
                rest = rest.dropFirst(2)
                result.append(Unicode.Scalar(UInt8(digits, radix: 16) ?? 0))
            default: result.append(kind)
            }
        }
        return String(result)
    }
}
