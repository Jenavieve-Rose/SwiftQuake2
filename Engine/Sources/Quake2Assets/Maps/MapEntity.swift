// SPDX-License-Identifier: GPL-2.0-or-later
// SpawnEntities and ED_ParseEdict of id's game/g_spawn.c.
import Quake2Foundation

/// An object in a map as its text describes it: a list of keys and values.
///
/// ```swift
/// for entity in try map.entities() where entity["classname"] == "light" { count += 1 }
/// ```
public struct MapEntity: Sendable, Hashable {
    /// A key and its value.
    public struct Pair: Sendable, Hashable {
        /// The key, such as `classname`.
        public let key: String

        /// The value, always as text.
        public let value: String
    }

    /// The keys and values in the order of the text.
    ///
    /// A key can come twice.
    public let pairs: [Pair]

    /// Returns the value of a key.
    ///
    /// - Parameter key: The key, in any case.
    /// - Returns: The last value that the text gives it, which is the one that counts in id's game, or `nil`.
    public subscript(key: String) -> String? {
        pairs.last { $0.key.isEqualIgnoringASCIICase(to: key) }?.value
    }

    /// Splits the text of a map.
    ///
    /// - Parameters:
    ///   - text: The text.
    ///   - file: The map's name, for errors.
    /// - Returns: The objects in the order of the text.
    /// - Throws: `MalformedDataError` for a missing brace, or a key without a value.
    static func list(in text: String, file: String) throws(MalformedDataError) -> [MapEntity] {
        var parser = TextParser(text)
        var entities: [MapEntity] = []
        while let token = parser.next() {
            guard token.hasPrefix("{") else {
                throw malformed("\(token) stands where { should", parser, file)
            }
            entities.append(try next(in: &parser, file: file))
        }
        return entities
    }

    /// Reads the keys and values of one object, up to and with its closing brace.
    ///
    /// - Parameters:
    ///   - parser: The parser, past the opening brace.
    ///   - file: The map's name, for errors.
    /// - Returns: The object.
    /// - Throws: `MalformedDataError` if the text ends first or a key has no value.
    private static func next(in parser: inout TextParser, file: String) throws(MalformedDataError) -> MapEntity {
        var pairs: [Pair] = []
        while let key = parser.next() {
            if key.hasPrefix("}") { return MapEntity(pairs: pairs) }
            guard let value = parser.next() else { break }
            guard !value.hasPrefix("}") else { throw malformed("\(key) has no value", parser, file) }
            pairs.append(Pair(key: key, value: value))
        }
        throw malformed("the last object has no closing brace", parser, file)
    }

    /// Returns an error at the place that a parser has come to.
    ///
    /// - Parameters:
    ///   - reason: What is wrong.
    ///   - parser: The parser.
    ///   - file: The map's name.
    /// - Returns: The error. Its place counts from the start of the text.
    private static func malformed(_ reason: String, _ parser: TextParser, _ file: String) -> MalformedDataError {
        MalformedDataError(file: file, section: "entities", offset: parser.position, reason: .invalid(reason))
    }
}
