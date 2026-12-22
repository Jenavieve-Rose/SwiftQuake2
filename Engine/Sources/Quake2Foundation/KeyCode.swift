// SPDX-License-Identifier: GPL-2.0-or-later
// The key numbers of id's client/keys.h and the names of keys.c.

/// A key, a mouse button or a button of a game controller, by the number that id's code gives it.
///
/// The number of a key that types a character is that character's, in small letters. The others have numbers from
/// 127 up, and names for the `bind` command.
///
/// ```swift
/// KeyCode(name: "MOUSE1") == .mouse1
/// KeyCode(ascii: "w").name  // "w"
/// ```
public struct KeyCode: RawRepresentable, Hashable, Sendable {
    /// The key's number, which configuration files never show but button commands carry.
    public let rawValue: UInt8

    /// Creates a key from its number.
    ///
    /// - Parameter rawValue: The number. All 256 are allowed, though not all have a name.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    /// Creates the key that types a character.
    ///
    /// - Parameter character: An ASCII character. For a letter, the small one is the key.
    public init(ascii character: Unicode.Scalar) {
        rawValue = UInt8(ascii: character)
    }

    /// Creates a key from the name that `bind` takes (`Key_StringToKeynum`).
    ///
    /// - Parameter name: One character, or a name such as `MOUSE1` in either case. The result is `nil` for any
    ///   other text. id's code took a character from 128 up for a place in front of its table (bug B-1.4).
    public init?(name: String) {
        let bytes = name.latin1Bytes
        if bytes.count == 1 {
            self.init(rawValue: bytes[0])
        } else if let match = Self.names.first(where: { $0.name.isEqualIgnoringASCIICase(to: name) }) {
            self = match.key
        } else {
            return nil
        }
    }

    /// The name that `bind` takes, or `<UNKNOWN KEYNUM>` for a key without one (`Key_KeynumToString`).
    public var name: String {
        if (33..<127).contains(rawValue) { return String(latin1: [rawValue]) }
        return Self.names.first { $0.key == self }?.name ?? "<UNKNOWN KEYNUM>"
    }
}
