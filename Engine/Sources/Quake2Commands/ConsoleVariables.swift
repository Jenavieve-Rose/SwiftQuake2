// SPDX-License-Identifier: GPL-2.0-or-later
// The Cvar_ functions of id's qcommon/cvar.c.
public import Quake2Foundation

/// Every console variable, by name (`cvar_vars`).
///
/// A variable that must not change now isn't changed, and a message says so; the owner takes the messages with
/// ``takeOutput()``.
///
/// ```swift
/// var variables = ConsoleVariables()
/// variables.register("sv_gravity", default: "800", flags: .serverInfo)
/// variables.set("sv_gravity", to: "100")
/// ```
public struct ConsoleVariables: Sendable {
    /// The variables that `$name` never gives, because a server could then ask a player for them (bug B-1.3).
    private static let passwordNames: Set = ["password", "rcon_password", "spectator_password"]

    /// The variable whose value is the game's folder.
    private static let gameFolderName = "game"

    /// The variables in the order in which they were made.
    private var variables: [ConsoleVariable] = []

    /// The position of each variable by name.
    private var positions: [String: Int] = [:]

    /// The messages that the owner hasn't taken.
    private var output = ""

    /// The game's new folder, until the owner has taken it.
    private var gameFolderChange: String?

    /// A Boolean value that indicates whether a server is running, so that latched variables wait (`Com_ServerState`).
    public var isServerRunning = false

    /// A Boolean value that indicates whether the server has yet to hear of a change (`userinfo_modified`).
    public var isUserInfoModified = false

    /// Creates a store without variables.
    public init() {}

    // MARK: Reading

    /// The variables from the newest to the oldest, which is the order of id's list.
    ///
    /// - Complexity: O(*n*), where *n* is the number of variables.
    public var all: [ConsoleVariable] {
        variables.reversed()
    }

    /// Returns a variable, or `nil` if there is none with this name (`Cvar_FindVar`).
    ///
    /// - Parameter name: The name in its own case.
    public subscript(name: String) -> ConsoleVariable? {
        positions[name].map { variables[$0] }
    }

    /// Returns the text that `$name` stands for in a command.
    ///
    /// - Parameter name: The variable's name.
    /// - Returns: The value, or an empty string for a password or for a variable that doesn't exist.
    public func macroValue(named name: String) -> String {
        Self.passwordNames.contains(name) ? "" : self[name]?.text ?? ""
    }

    /// Returns the variable that the start of a word stands for (`Cvar_CompleteVariable`).
    ///
    /// - Parameter start: What the player has typed.
    /// - Returns: An exact match, or else the newest variable that begins like that.
    public func completion(for start: String) -> String? {
        guard !start.isEmpty else { return nil }
        return positions[start] == nil ? variables.last { $0.name.hasPrefix(start) }?.name : start
    }

    /// Returns whether a variable has changed since the last call, and forgets the change.
    ///
    /// - Parameter name: The variable's name.
    /// - Returns: `true` if the variable exists and has changed.
    @discardableResult
    public mutating func takeModification(of name: String) -> Bool {
        guard let position = positions[name] else { return false }
        defer { variables[position].isModified = false }
        return variables[position].isModified
    }

    /// Takes the messages printed since the last call.
    ///
    /// - Returns: The messages with their line ends, or an empty string.
    public mutating func takeOutput() -> String {
        defer { output = "" }
        return output
    }

    /// Takes the game's new folder, if `game` has changed since the last call.
    ///
    /// - Returns: The folder's name, which is empty for the base game, or `nil` if it hasn't changed.
    public mutating func takeGameFolderChange() -> String? {
        defer { gameFolderChange = nil }
        return gameFolderChange
    }

    // MARK: Writing

    /// Creates a variable, or adds rules to the one that exists (`Cvar_Get`).
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - defaultText: The value of a new variable. One that exists keeps its own.
    ///   - flags: The rules.
    public mutating func register(_ name: String, default defaultText: String, flags: ConsoleVariable.Flags) {
        let new = ConsoleVariable(name: name, text: defaultText, flags: flags)
        if new.isInfo, !InfoString.accepts(name) {
            output += "invalid info cvar name\n"
        } else if let position = positions[name] {
            if flags.contains(.userInfo), !variables[position].flags.contains(.userInfo) { isUserInfoModified = true }
            variables[position].flags.formUnion(flags)
        } else if new.isInfo, !InfoString.accepts(defaultText) {
            output += "invalid info cvar value\n"
        } else {
            if flags.contains(.userInfo) { isUserInfoModified = true }
            positions[name] = variables.count
            variables.append(new)
        }
    }

    /// Changes a variable by its rules, or creates it (`Cvar_Set`).
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - text: The new value.
    public mutating func set(_ name: String, to text: String) {
        guard let position = checkedPosition(of: name, for: text) else { return }
        let variable = variables[position]
        if variable.flags.contains(.writeProtected) {
            output += "\(name) is write protected.\n"
        } else if variable.flags.contains(.latch) {
            guard text != variable.latchedText ?? variable.text else { return }
            if isServerRunning {
                output += "\(name) will be changed for next game.\n"
                variables[position].latchedText = text
            } else {
                // id's code kept a pointer to the freed value that waited (bug B-1.4).
                variables[position].latchedText = nil
                variables[position].text = text
                noteGameFolder(variables[position])
            }
        } else {
            change(position, to: text)
        }
    }

    /// Changes a variable whatever its rules, or creates it (`Cvar_ForceSet`).
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - text: The new value.
    public mutating func forceSet(_ name: String, to text: String) {
        guard let position = checkedPosition(of: name, for: text) else { return }
        variables[position].latchedText = nil
        change(position, to: text)
    }

    /// Changes a variable to a number, or creates it (`Cvar_SetValue`).
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - number: The new value, which gets six decimals unless it is whole.
    public mutating func set(_ name: String, to number: Float) {
        set(name, to: Int32(exactly: number).map { String($0) } ?? number.fixedPointText)
    }

    /// Changes a variable and its rules, or creates it (`Cvar_FullSet`).
    ///
    /// Only the engine calls this; the player's `set` respects the old rules (bug B-1.9).
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - text: The new value.
    ///   - flags: The new rules, which replace the old ones.
    public mutating func replace(_ name: String, with text: String, flags: ConsoleVariable.Flags) {
        guard let position = positions[name] else {
            register(name, default: text, flags: flags)
            return
        }
        // id's code looked at the old rules only (bug B-1.15) and left a value that waited in place (bug B-1.10).
        if variables[position].flags.union(flags).contains(.userInfo) { isUserInfoModified = true }
        variables[position].latchedText = nil
        variables[position].isModified = true
        variables[position].text = text
        variables[position].flags = flags
    }

    /// Gives every latched variable the value that waits for it, as a new game starts (`Cvar_GetLatchedVars`).
    public mutating func applyLatchedValues() {
        for position in variables.indices.reversed() {
            guard let text = variables[position].latchedText else { continue }
            variables[position].text = text
            variables[position].latchedText = nil
            noteGameFolder(variables[position])
        }
    }

    /// Returns the variables with a rule as an info string (`Cvar_Userinfo`, `Cvar_Serverinfo`).
    ///
    /// - Parameter flag: ``ConsoleVariable/Flags/userInfo`` or ``ConsoleVariable/Flags/serverInfo``.
    /// - Returns: The info string, with the newest variable first. One that doesn't fit is left out, with a message.
    public mutating func infoString(of flag: ConsoleVariable.Flags) -> InfoString {
        var info = InfoString()
        for variable in all where variable.flags.contains(flag) {
            do throws(InfoStringError) {
                try info.set(variable.text, forKey: variable.name)
            } catch {
                output += error.message
            }
        }
        return info
    }

    /// Returns the position of a variable that may take a value, and creates one that doesn't exist.
    ///
    /// - Parameters:
    ///   - name: The variable's name.
    ///   - text: The value.
    /// - Returns: The position, or `nil` if there is nothing left to do.
    private mutating func checkedPosition(of name: String, for text: String) -> Int? {
        guard let position = positions[name] else {
            register(name, default: text, flags: [])
            return nil
        }
        if variables[position].isInfo, !InfoString.accepts(text) {
            output += "invalid info cvar value\n"
            return nil
        }
        return position
    }

    /// Changes a variable's value and marks it, unless it has that value.
    ///
    /// - Parameters:
    ///   - position: The variable's position.
    ///   - text: The new value.
    private mutating func change(_ position: Int, to text: String) {
        guard variables[position].text != text else { return }
        variables[position].text = text
        variables[position].isModified = true
        if variables[position].flags.contains(.userInfo) { isUserInfoModified = true }
    }

    /// Keeps the game's new folder for the owner, if the variable is the one that names it.
    ///
    /// - Parameter variable: A variable that has changed.
    private mutating func noteGameFolder(_ variable: ConsoleVariable) {
        if variable.name == Self.gameFolderName { gameFolderChange = variable.text }
    }

    /// Prints a message with the next ones that the owner takes.
    ///
    /// - Parameter message: The message with its line end.
    mutating func print(_ message: String) {
        output += message
    }
}

extension InfoString {
    /// Returns whether a variable's name or value may be part of an info string (`Cvar_InfoValidate`).
    ///
    /// - Parameter text: The name or value.
    /// - Returns: `false` if it has a backslash, a quotation mark or a semicolon.
    fileprivate static func accepts(_ text: String) -> Bool {
        !text.utf8.contains { "\\\";".utf8.contains($0) }
    }
}
