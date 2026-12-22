// SPDX-License-Identifier: GPL-2.0-or-later
// COM_InitArgv of id's qcommon/common.c; Cbuf_AddEarlyCommands and Cbuf_AddLateCommands of cmd.c.
public import Quake2Foundation

/// The commands that the program was started with, such as `+set game xatrix +map xware`.
///
/// A `+` at the start of an argument begins a command. A `-` there ends one, unless it is the sign of a number. In
/// id's code both did so anywhere, so `+connect my-server.com` connected to `my` (bug B-1.11).
///
/// ```swift
/// let launch = try LaunchArguments(Swift.CommandLine.arguments)
/// interpreter.append(launch.settings)
/// ```
public struct LaunchArguments: Sendable, Hashable {
    /// The largest number of arguments (`MAX_NUM_ARGVS` of `common.c`).
    public static let maximumCount = 50

    /// The command that runs before the others.
    private static let settingCommand = "+set"

    /// The `set` commands, which run before the configuration files and again after them, one on each line.
    public let settings: String

    /// The other commands, which run once everything has started, one on each line.
    public let commands: String

    /// Creates the arguments of a program that was started without any.
    public init() {
        settings = ""
        commands = ""
    }

    /// Splits a command line into commands.
    ///
    /// - Parameter arguments: The program's arguments, its own name included. One of 128 characters or more counts
    ///   as empty.
    /// - Throws: ``EngineError/fatal(_:)`` if there are more than 50.
    public init(_ arguments: [String]) throws(EngineError) {
        guard arguments.count <= Self.maximumCount else { throw .fatal("argc > MAX_NUM_ARGVS") }
        let words = arguments.map { $0.latin1Bytes.count < TextParser.maximumTokenLength ? $0 : "" }

        var settings = ""
        var commands = ""
        var current: [String] = []
        var index = 0
        while index < words.count {
            let word = words[index]
            index += 1
            if word == Self.settingCommand {
                let setting = words[index...].prefix(2).map(Self.quoted) + ["", ""]
                settings += "set \(setting[0]) \(setting[1])\n"
                index = min(index + 2, words.count)
            } else if word.hasPrefix("+") {
                commands += Self.line(current)
                current = [String(word.dropFirst())]
            } else if Self.isOption(word) {
                commands += Self.line(current)
                current = []
            } else if !current.isEmpty {
                current.append(Self.quoted(word))
            }
        }
        self.settings = settings
        self.commands = commands + Self.line(current)
    }

    /// Returns a command with its line end, or nothing if it has no name.
    ///
    /// - Parameter words: The command's words.
    /// - Returns: The line.
    private static func line(_ words: [String]) -> String {
        words.first?.isEmpty ?? true ? "" : words.joined(separator: " ") + "\n"
    }

    /// Returns whether an argument is meant for the system or another program, such as `-NSDocument`.
    ///
    /// - Parameter word: The argument.
    /// - Returns: `true` if it starts with a minus sign and isn't a number.
    private static func isOption(_ word: String) -> Bool {
        guard word.hasPrefix("-") else { return false }
        return !(word.dropFirst().first.map { "0123456789.".contains($0) } ?? false)
    }

    /// Returns an argument as one word of a command.
    ///
    /// - Parameter word: The argument.
    /// - Returns: The argument, in quotation marks if it has a space. One with a quotation mark stays as it is,
    ///   since the console's language can't write that.
    private static func quoted(_ word: String) -> String {
        let bytes = word.latin1Bytes
        return bytes.contains(where: \.isWordSeparator) && !bytes.contains(UInt8(ascii: "\"")) ? "\"\(word)\"" : word
    }
}
