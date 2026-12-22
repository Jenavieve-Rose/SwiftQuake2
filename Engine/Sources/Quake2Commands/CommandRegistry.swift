// SPDX-License-Identifier: GPL-2.0-or-later
// Cmd_AddCommand, Cmd_RemoveCommand and Cmd_CompleteCommand of id's qcommon/cmd.c.
import Quake2Foundation

/// The commands that the interpreter runs itself.
enum BuiltInCommand: String, CaseIterable, Sendable {
    /// Lists the commands.
    case cmdlist

    /// Runs a script file.
    case exec

    /// Prints its arguments.
    case echo

    /// Gives a text a name that runs it.
    case alias

    /// Leaves the rest of the commands for the next frame.
    case wait

    /// Sets a console variable, and can make it part of the userinfo or the serverinfo.
    case set

    /// Lists the console variables.
    case cvarlist
}

/// The names of the commands, and what each one does (`cmd_functions`).
///
/// ```swift
/// var registry = CommandRegistry<ServerCommand>()
/// registry.add("status", .handler(.status))
/// ```
struct CommandRegistry<Handler: Sendable>: Sendable {
    /// What a command does.
    enum Target: Sendable {
        /// The interpreter runs it.
        case builtIn(BuiltInCommand)

        /// The owner of the interpreter runs it.
        case handler(Handler)

        /// The server runs it.
        case server
    }

    /// The commands in the order in which they were added.
    private var commands: [(name: String, target: Target)] = []

    /// The names from the newest to the oldest, which is the order of id's list.
    ///
    /// - Complexity: O(*n*), where *n* is the number of commands.
    var names: [String] {
        commands.reversed().map(\.name)
    }

    /// Adds a command.
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - target: What the command does.
    /// - Returns: `false` if there is already a command with exactly this name, which then stays.
    mutating func add(_ name: String, _ target: Target) -> Bool {
        guard !contains(name) else { return false }
        commands.append((name, target))
        return true
    }

    /// Removes a command.
    ///
    /// - Parameter name: The name.
    /// - Returns: `false` if there is no command with exactly this name.
    mutating func remove(_ name: String) -> Bool {
        guard let index = commands.firstIndex(where: { $0.name == name }) else { return false }
        commands.remove(at: index)
        return true
    }

    /// Returns whether there is a command with exactly this name (`Cmd_Exists`).
    ///
    /// - Parameter name: The name.
    /// - Returns: `true` if there is one.
    func contains(_ name: String) -> Bool {
        commands.contains { $0.name == name }
    }

    /// Returns what a typed command does.
    ///
    /// - Parameter name: The name in any case.
    /// - Returns: The newest match, or `nil` if there is none.
    func target(of name: String) -> Target? {
        commands.last { $0.name.isEqualIgnoringASCIICase(to: name) }?.target
    }
}
