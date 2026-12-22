// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation

/// A type that engine code can read a console variable as.
public protocol ConsoleVariableValue: Sendable {
    /// Creates the value of a variable.
    ///
    /// - Parameter variable: The variable.
    init(_ variable: ConsoleVariable)
}

extension Float: ConsoleVariableValue {
    /// Creates the number that the variable's text starts with.
    ///
    /// - Parameter variable: The variable.
    public init(_ variable: ConsoleVariable) {
        self = variable.value
    }
}

extension Int32: ConsoleVariableValue {
    /// Creates the variable's number without its fraction.
    ///
    /// - Parameter variable: The variable.
    public init(_ variable: ConsoleVariable) {
        self.init(truncatingLikeX86: Double(variable.value))
    }
}

extension Bool: ConsoleVariableValue {
    /// Creates `true` for any number but 0.
    ///
    /// - Parameter variable: The variable.
    public init(_ variable: ConsoleVariable) {
        self = variable.value != 0
    }
}

extension String: ConsoleVariableValue {
    /// Creates the variable's text.
    ///
    /// - Parameter variable: The variable.
    public init(_ variable: ConsoleVariable) {
        self = variable.text
    }
}

/// A console variable that engine code knows, with its type, so that its name is written down once.
///
/// ```swift
/// let timeScale = VariableReference<Float>("timescale", default: "1")
/// variables.register(timeScale)
/// clock.timeScale = variables[timeScale]
/// ```
public struct VariableReference<Value: ConsoleVariableValue>: Sendable, Hashable {
    /// The variable's name.
    public let name: String

    /// The value it has until someone changes it.
    public let defaultText: String

    /// The rules it follows.
    public let flags: ConsoleVariable.Flags

    /// Creates a reference.
    ///
    /// It does nothing until it is registered.
    ///
    /// - Parameters:
    ///   - name: The variable's name.
    ///   - defaultText: The value it has until someone changes it.
    ///   - flags: The rules it follows.
    public init(_ name: String, default defaultText: String, flags: ConsoleVariable.Flags = []) {
        self.name = name
        self.defaultText = defaultText
        self.flags = flags
    }
}

extension ConsoleVariables {
    /// Creates a variable that engine code knows, unless it exists.
    ///
    /// - Parameter reference: The reference.
    public mutating func register(_ reference: VariableReference<some ConsoleVariableValue>) {
        register(reference.name, default: reference.defaultText, flags: reference.flags)
    }

    /// Returns the value of a variable, or its default if it doesn't exist.
    ///
    /// - Parameter reference: The reference.
    public subscript<Value>(reference: VariableReference<Value>) -> Value {
        let variable = self[reference.name]
        return Value(
            variable ?? ConsoleVariable(name: reference.name, text: reference.defaultText, flags: reference.flags))
    }
}
