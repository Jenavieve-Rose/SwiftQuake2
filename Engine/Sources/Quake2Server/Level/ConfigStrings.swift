// SPDX-License-Identifier: GPL-2.0-or-later
// server_t's configstrings and their use in id's server/sv_init.c and sv_game.c.
import Foundation
import Quake2Foundation
public import Quake2Networking

/// The 2,080 texts that every client of a level has: the names of its models, sounds and images, and more.
///
/// They lie side by side, 64 bytes each. The status bar is one text over 24 places, and a client that joins is sent
/// the rest of it again from the start of each place, so the layout is part of what is sent.
///
/// ```swift
/// var texts = ConfigStrings()
/// texts.set(.mapName, to: "Outer Base")
/// texts[.mapName]  // "Outer Base"
/// ```
public struct ConfigStrings: Sendable, Hashable {
    /// The size of one place in bytes, with the zero at the end (`MAX_QPATH`).
    private static let slotSize = 64

    /// How many places the status bar runs over.
    private static let statusBarSlots =
        ConfigStringIndex.airAcceleration.rawValue - ConfigStringIndex.statusBar.rawValue

    /// All places, one behind the other.
    private var bytes = [UInt8](repeating: 0, count: ConfigStringIndex.count * slotSize)

    /// Creates texts that are all empty.
    public init() {}

    /// Accesses the text from the start of a place up to its zero.
    ///
    /// - Parameter index: The place.
    public subscript(index: ConfigStringIndex) -> String {
        String(latin1Until0: bytes[(index.rawValue * Self.slotSize)...])
    }

    /// Returns whether a place is empty.
    ///
    /// - Parameter index: The place.
    /// - Returns: `true` if it holds no text.
    public func isEmpty(_ index: ConfigStringIndex) -> Bool {
        bytes[index.rawValue * Self.slotSize] == 0
    }

    /// Returns a text as it fits into a place.
    ///
    /// id's code let a long text run into the next places and past the end (bug B-0.7).
    ///
    /// - Parameters:
    ///   - text: The text.
    ///   - index: The place.
    /// - Returns: The first 63 characters, or 1,535 for the status bar.
    public static func fitting(_ text: String, into index: ConfigStringIndex) -> String {
        let slots = index == .statusBar ? statusBarSlots : 1
        return String(latin1: text.latin1Bytes.prefix(slots * slotSize - 1))
    }

    /// Changes a text.
    ///
    /// What was behind the end of the new text stays, as in id's code.
    ///
    /// - Parameters:
    ///   - index: The place.
    ///   - text: The new text, which is cut if it is too long.
    /// - Returns: `false` if the text was cut.
    @discardableResult
    public mutating func set(_ index: ConfigStringIndex, to text: String) -> Bool {
        let new = Self.fitting(text, into: index).latin1Bytes + [0]
        let start = index.rawValue * Self.slotSize
        bytes.replaceSubrange(start..<start + new.count, with: new)
        return new.count - 1 == text.unicodeScalars.count
    }
}

extension ConfigStrings: Codable {
    /// Reads the texts from a saved game, where each place is a piece of data without the zeros at its end.
    ///
    /// - Parameter decoder: Where they come from.
    /// - Throws: `DecodingError` if there are too few or too many places, or one is too long.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let places = try container.decode([Data].self)
        // The last byte of all has to be a zero, where the last text ends.
        guard places.count == ConfigStringIndex.count, places.allSatisfy({ $0.count <= Self.slotSize }),
            places.last?.count != Self.slotSize
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "bad config strings") }
        bytes = places.flatMap { $0 + [UInt8](repeating: 0, count: Self.slotSize - $0.count) }
    }

    /// Writes the texts to a saved game.
    ///
    /// - Parameter encoder: Where they go.
    /// - Throws: `EncodingError` if they can't be written.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(
            stride(from: 0, to: bytes.count, by: Self.slotSize).map { start in
                let place = bytes[start..<start + Self.slotSize]
                return Data(place[..<((place.lastIndex { $0 != 0 } ?? start - 1) + 1)])
            })
    }
}
