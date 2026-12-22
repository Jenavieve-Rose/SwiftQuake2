// SPDX-License-Identifier: GPL-2.0-or-later
// Key_SetBinding and the command functions of id's client/keys.c.
public import Quake2Foundation

/// The commands that change or show the key bindings.
///
/// The owner of the interpreter registers them, and passes each one to ``KeyBindings/perform(_:_:)``.
public enum KeyCommand: String, CaseIterable, Sendable {
    /// Attaches a command to a key, or shows the one it has.
    case bind

    /// Removes the command from a key.
    case unbind

    /// Removes the commands from all keys.
    case unbindAll = "unbindall"

    /// Lists the keys that have a command.
    case bindList = "bindlist"
}

/// The command that each key runs (`keybindings`).
///
/// ```swift
/// var bindings = KeyBindings()
/// bindings[.mouse1] = "+attack"
/// ```
public struct KeyBindings: Sendable, Hashable {
    /// The number of keys that id's code has room for.
    private static let keyCount = 256

    /// The commands by key number.
    ///
    /// A key that has been unbound has an empty one.
    private var commands: [String?] = Array(repeating: nil, count: keyCount)

    /// Creates bindings for no key.
    public init() {}

    /// The command of a key, or `nil` if the key has never had one.
    ///
    /// - Parameter key: The key.
    public subscript(key: KeyCode) -> String? {
        get { commands[Int(key.rawValue)] }
        set { commands[Int(key.rawValue)] = newValue }
    }

    /// Runs one of the commands that change or show the bindings.
    ///
    /// - Parameters:
    ///   - command: The command.
    ///   - line: Its arguments.
    /// - Returns: What the console prints, with its line ends.
    public mutating func perform(_ command: KeyCommand, _ line: CommandLine) -> String {
        switch command {
        case .bind: return bind(line)
        case .unbind:
            guard line.arguments.count == 2 else { return "unbind <key> : remove commands from a key\n" }
            guard let key = KeyCode(name: line[1]) else { return "\"\(line[1])\" isn't a valid key\n" }
            self[key] = ""
            return ""
        case .unbindAll:
            commands = commands.map { $0 == nil ? nil : "" }
            return ""
        case .bindList: return bound.map { "\($0.key.name) \"\($0.command)\"\n" }.joined()
        }
    }

    /// The commands that bring the bindings back, for the configuration file (`Key_WriteBindings`).
    ///
    /// - Complexity: O(1), since the number of keys is fixed.
    public var configurationText: String {
        bound.map { "bind \($0.key.name) \"\($0.command)\"\n" }.joined()
    }

    /// The keys that have a command, by their numbers.
    ///
    /// - Complexity: O(1), since the number of keys is fixed.
    private var bound: [(key: KeyCode, command: String)] {
        zip(UInt8.min...UInt8.max, commands).compactMap { number, command in
            guard let command, !command.isEmpty else { return nil }
            return (KeyCode(rawValue: number), command)
        }
    }

    /// Attaches a command to a key, or shows the one it has (`Key_Bind_f`).
    ///
    /// - Parameter line: The command `bind` with its arguments.
    /// - Returns: What the console prints.
    private mutating func bind(_ line: CommandLine) -> String {
        guard line.arguments.count > 1 else { return "bind <key> [command] : attach a command to a key\n" }
        guard let key = KeyCode(name: line[1]) else { return "\"\(line[1])\" isn't a valid key\n" }
        guard line.arguments.count > 2 else {
            return self[key].map { "\"\(line[1])\" = \"\($0)\"\n" } ?? "\"\(line[1])\" is not bound\n"
        }
        self[key] = line.joinedArguments(from: 2)
        return ""
    }
}
