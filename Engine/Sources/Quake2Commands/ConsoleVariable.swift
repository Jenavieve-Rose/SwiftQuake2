// SPDX-License-Identifier: GPL-2.0-or-later
// cvar_t and the CVAR_ flags of id's game/q_shared.h.
import Quake2Foundation

/// A setting that the player, a script or a server can change by name (`cvar_t`).
///
/// ```swift
/// if let gravity = variables["sv_gravity"] { fall(by: gravity.value) }
/// ```
public struct ConsoleVariable: Sendable, Hashable {
    /// The rules that a variable follows.
    public struct Flags: OptionSet, Sendable, Hashable {
        /// The rules as id's bits.
        public let rawValue: UInt8

        /// Creates a set from id's bits.
        ///
        /// - Parameter rawValue: The bits.
        public init(rawValue: UInt8) {
            self.rawValue = rawValue
        }

        /// It is saved in the configuration file (`CVAR_ARCHIVE`).
        public static let archive = Flags(rawValue: 1)

        /// It is part of what a player tells the server (`CVAR_USERINFO`).
        public static let userInfo = Flags(rawValue: 2)

        /// It is part of what a server tells everyone (`CVAR_SERVERINFO`).
        public static let serverInfo = Flags(rawValue: 4)

        /// Only the command line and the engine can change it (`CVAR_NOSET`).
        public static let writeProtected = Flags(rawValue: 8)

        /// A change waits until the next game starts (`CVAR_LATCH`).
        public static let latch = Flags(rawValue: 16)
    }

    /// The name, whose case matters.
    public let name: String

    /// The value as text (`string`).
    public internal(set) var text: String {
        didSet { value = Float(Double(cText: text)) }
    }

    /// The value that takes over when the next game starts, if there is one (`latched_string`).
    public internal(set) var latchedText: String?

    /// The rules.
    public internal(set) var flags: Flags

    /// A Boolean value that indicates whether the value has changed since the engine last looked (`modified`).
    public internal(set) var isModified = true

    /// The value as a number, or 0 if the text doesn't start with one.
    public private(set) var value: Float

    /// Creates a variable.
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - text: The value.
    ///   - flags: The rules.
    init(name: String, text: String, flags: Flags) {
        self.name = name
        self.text = text
        self.flags = flags
        value = Float(Double(cText: text))
    }

    /// A Boolean value that indicates whether the variable is part of an info string.
    var isInfo: Bool {
        !flags.isDisjoint(with: [.userInfo, .serverInfo])
    }
}
