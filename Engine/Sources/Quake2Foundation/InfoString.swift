// SPDX-License-Identifier: GPL-2.0-or-later
// The Info_ functions of id's game/q_shared.c, and Info_Print of qcommon/common.c.

/// Keys and values in one text, such as `\name\Bitterman\skin\male/grunt`.
///
/// Players send their settings to a server in this form, and servers answer browsers with it.
///
/// ```swift
/// var info = InfoString()
/// try info.set("Bitterman", forKey: "name")
/// info["name"]  // "Bitterman"
/// ```
public struct InfoString: Sendable, Hashable {
    /// The length at which a key is too long (`MAX_INFO_KEY` of `q_shared.h`).
    public static let maximumKeyLength = 64

    /// The length at which a value is too long (`MAX_INFO_VALUE` of `q_shared.h`).
    public static let maximumValueLength = 64

    /// The size of id's buffer for the whole text, its zero included (`MAX_INFO_STRING` of `q_shared.h`).
    public static let maximumLength = 512

    /// The width that ``listing`` gives to keys.
    private static let listingKeyWidth = 20

    /// A key and its value, as they stand in the text.
    private struct Entry {
        /// The key.
        let key: ArraySlice<UInt8>

        /// The value, or `nil` if the text ends after the key.
        let value: ArraySlice<UInt8>?

        /// The place of the entry, with the backslash in front of it.
        let range: Range<Int>
    }

    /// The text's bytes.
    private var bytes: [UInt8]

    /// Creates an info string without keys.
    public init() {
        bytes = []
    }

    /// Creates an info string from a text, such as one from the network.
    ///
    /// - Parameter text: The text, which isn't checked. ``isValid`` tells whether id's game accepts it.
    public init(text: String) {
        bytes = text.latin1Bytes
    }

    /// The whole text.
    ///
    /// - Complexity: O(*n*), where *n* is the length of the text.
    public var text: String {
        String(latin1: bytes)
    }

    /// A Boolean value that indicates whether the text is safe to put in a command (`Info_Validate`).
    ///
    /// - Complexity: O(*n*), where *n* is the length of the text.
    public var isValid: Bool {
        !bytes.contains(UInt8(ascii: "\"")) && !bytes.contains(UInt8(ascii: ";"))
    }

    /// Returns the value of a key (`Info_ValueForKey`).
    ///
    /// - Parameter key: The key, whose case matters.
    /// - Returns: The first value under that key, or `nil` if there is none.
    public subscript(key: String) -> String? {
        let wanted = key.latin1Bytes
        guard let entry = entries.first(where: { $0.key.elementsEqual(wanted) }) else { return nil }
        return entry.value.map { String(latin1: $0) }
    }

    /// Takes a key and its value out of the text (`Info_RemoveKey`).
    ///
    /// - Parameter key: The key. Nothing happens if it isn't there.
    public mutating func removeValue(forKey key: String) {
        remove(key.latin1Bytes)
    }

    /// Gives a key a value, at the end of the text (`Info_SetValueForKey`).
    ///
    /// The text keeps ASCII only: the high bit of each character is dropped, and then control characters are left
    /// out. So are characters that the lost bit turned into a forbidden one, which id's code let through (bug
    /// B-1.5).
    ///
    /// - Parameters:
    ///   - value: The new value. An empty one takes the key out.
    ///   - key: The key.
    /// - Throws: ``InfoStringError`` if the key or the value isn't allowed, or if there is no room. The text then
    ///   stays as it was; id's code had already lost the old value when there was no room (bug B-1.12).
    public mutating func set(_ value: String, forKey key: String) throws(InfoStringError) {
        let keyBytes = key.latin1Bytes
        let valueBytes = value.latin1Bytes
        try Self.check(key: keyBytes, value: valueBytes)
        let newKey = Self.cleaned(keyBytes, without: "\\\";")

        var result = self
        result.remove(newKey)
        if !valueBytes.isEmpty {
            // The length counts characters that are then left out, as id's does.
            let length = result.bytes.count + keyBytes.count + valueBytes.count + 2
            guard length < Self.maximumLength else { throw .full }
            result.bytes += [UInt8(ascii: "\\")] + newKey
            result.bytes += [UInt8(ascii: "\\")] + Self.cleaned(valueBytes, without: "\\\"")
        }
        self = result
    }

    /// The keys and values as the console lists them, one on each line (`Info_Print`).
    ///
    /// - Complexity: O(*n*), where *n* is the length of the text.
    public var listing: String {
        entries.map { entry in
            let key = String(latin1: entry.key)
            let padding = String(repeating: " ", count: max(0, Self.listingKeyWidth - entry.key.count))
            return key + padding + (entry.value.map { String(latin1: $0) } ?? "MISSING VALUE") + "\n"
        }.joined()
    }

    /// The keys and values in order.
    ///
    /// - Complexity: O(*n*), where *n* is the length of the text.
    private var entries: [Entry] {
        let separator = UInt8(ascii: "\\")
        var result: [Entry] = []
        var start = 0
        while start < bytes.count {
            let keyStart = bytes[start] == separator ? start + 1 : start
            guard keyStart < bytes.count else { break }
            let key = bytes[keyStart...].prefix { $0 != separator }
            guard key.endIndex < bytes.count else {
                result.append(Entry(key: key, value: nil, range: start..<key.endIndex))
                break
            }
            let value = bytes[(key.endIndex + 1)...].prefix { $0 != separator }
            result.append(Entry(key: key, value: value, range: start..<value.endIndex))
            start = value.endIndex
        }
        return result
    }

    /// Takes the first entry with a key out of the text.
    ///
    /// - Parameter key: The key's bytes.
    private mutating func remove(_ key: [UInt8]) {
        guard let entry = entries.first(where: { $0.key.elementsEqual(key) }), entry.value != nil else { return }
        bytes.removeSubrange(entry.range)
    }

    /// Checks a key and a value in id's order.
    ///
    /// - Parameters:
    ///   - key: The key's bytes.
    ///   - value: The value's bytes.
    /// - Throws: The first reason why they aren't allowed.
    private static func check(key: [UInt8], value: [UInt8]) throws(InfoStringError) {
        let both = key + value
        if both.contains(UInt8(ascii: "\\")) { throw .backslash }
        if key.contains(UInt8(ascii: ";")) { throw .semicolon }
        if both.contains(UInt8(ascii: "\"")) { throw .quotationMark }
        if key.count >= maximumKeyLength || value.count >= maximumValueLength { throw .tooLong }
    }

    /// Returns the characters of a text that an info string keeps.
    ///
    /// - Parameters:
    ///   - text: The bytes as the player gave them.
    ///   - forbidden: The characters that must not come out.
    /// - Returns: Printable ASCII without the forbidden characters.
    private static func cleaned(_ text: [UInt8], without forbidden: String) -> [UInt8] {
        text.map { $0 & 127 }.filter { (32..<127).contains($0) && !forbidden.utf8.contains($0) }
    }
}

/// A reason why ``InfoString`` refuses a key or a value.
public enum InfoStringError: Error, Hashable, Sendable {
    /// The key or the value has a backslash, which separates them.
    case backslash

    /// The key has a semicolon.
    case semicolon

    /// The key or the value has a quotation mark.
    case quotationMark

    /// The key or the value has 64 characters or more.
    case tooLong

    /// The text has no room for them.
    case full

    /// The message that id's code prints, with its line end.
    public var message: String {
        switch self {
        case .backslash: "Can't use keys or values with a \\\n"
        case .semicolon: "Can't use keys or values with a semicolon\n"
        case .quotationMark: "Can't use keys or values with a \"\n"
        case .tooLong: "Keys and values must be < 64 characters.\n"
        case .full: "Info string length exceeded\n"
        }
    }
}

extension InfoString: Codable {
    /// Reads an info string from a saved game, where it is one text.
    ///
    /// - Parameter decoder: Where it comes from.
    /// - Throws: `DecodingError` if the text is longer than id's buffer, or holds what players can't send.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(text: try container.decode(String.self))
        guard bytes.count < Self.maximumLength, isValid else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "bad info string")
        }
    }

    /// Writes the info string to a saved game, as one text.
    ///
    /// - Parameter encoder: Where it goes.
    /// - Throws: `EncodingError` if it can't be written.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}
