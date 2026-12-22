// SPDX-License-Identifier: GPL-2.0-or-later
// Cmd_AddCommand, Cmd_RemoveCommand and the completion of id's qcommon/cmd.c.

extension CommandInterpreter {
    /// Adds a command that the owner runs (`Cmd_AddCommand`).
    ///
    /// A name that is taken is refused, with a message.
    ///
    /// - Parameters:
    ///   - name: The command's name.
    ///   - handler: What comes back in ``CommandAction/run(_:_:)``.
    public mutating func register(_ name: String, handler: Handler) {
        register(name, target: .handler(handler))
    }

    /// Adds a command that only the server knows, so that completion finds it.
    ///
    /// - Parameter name: The command's name.
    public mutating func registerForwarded(_ name: String) {
        register(name, target: .server)
    }

    /// Removes a command (`Cmd_RemoveCommand`), or prints that there is none.
    ///
    /// - Parameter name: The command's name.
    public mutating func unregister(_ name: String) {
        if !registry.remove(name) { output += "Cmd_RemoveCommand: \(name) not added\n" }
    }

    /// Returns whether a command exists (`Cmd_Exists`).
    ///
    /// Aliases don't count.
    ///
    /// - Parameter name: The command's name, in its own case.
    /// - Returns: `true` if there is such a command.
    public func hasCommand(_ name: String) -> Bool {
        registry.contains(name)
    }

    /// Returns the command, alias or variable that the start of a word stands for.
    ///
    /// - Parameter start: What the player has typed.
    /// - Returns: The name, or `nil` if nothing begins like that.
    public func completion(for start: String) -> String? {
        commandCompletion(for: start) ?? variables.completion(for: start)
    }

    /// Returns the command or alias that the start of a word stands for (`Cmd_CompleteCommand`).
    ///
    /// - Parameter start: What the player has typed.
    /// - Returns: An exact match, or else the newest command or then alias that begins like that.
    public func commandCompletion(for start: String) -> String? {
        guard !start.isEmpty else { return nil }
        let names = registry.names + aliases.reversed().map(\.name)
        return names.contains(start) ? start : names.first { $0.hasPrefix(start) }
    }

    /// Adds a command.
    ///
    /// - Parameters:
    ///   - name: The command's name.
    ///   - target: What it does.
    private mutating func register(_ name: String, target: CommandRegistry<Handler>.Target) {
        if variables[name].map({ !$0.text.isEmpty }) ?? false {
            output += "Cmd_AddCommand: \(name) already defined as a var\n"
        } else if !registry.add(name, target) {
            output += "Cmd_AddCommand: \(name) already defined\n"
        }
    }
}
