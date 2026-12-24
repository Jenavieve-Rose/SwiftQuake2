// SPDX-License-Identifier: GPL-2.0-or-later
// The numbers that id's protocol uses for entities, models and sounds, each as a type of its own.

/// The number of an entity, from 0, the world, to 1,023.
///
/// ```swift
/// EntityNumber(1)     // the first player
/// EntityNumber(1024)  // nil
/// ```
public struct EntityNumber: Sendable, Hashable, Comparable {
    /// The number.
    public let index: Int

    /// The map itself.
    public static let world = EntityNumber(unchecked: 0)

    /// Creates a number if there can be such an entity.
    ///
    /// - Parameter index: The number.
    public init?(_ index: Int) {
        guard 0..<MessageLimits.entityCount ~= index else { return nil }
        self.index = index
    }

    /// Creates a number that is known to be right.
    ///
    /// - Parameter index: The number.
    private init(unchecked index: Int) {
        self.index = index
    }

    /// Returns whether one number comes before another.
    ///
    /// - Parameters:
    ///   - left: The one.
    ///   - right: The other.
    /// - Returns: `true` if it is smaller.
    public static func < (left: EntityNumber, right: EntityNumber) -> Bool {
        left.index < right.index
    }
}

extension EntityNumber: Codable {
    /// Reads a number from a saved game.
    ///
    /// - Parameter decoder: Where it comes from.
    /// - Throws: `DecodingError` if there can't be such an entity.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let number = EntityNumber(try container.decode(Int.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "bad entity number")
        }
        self = number
    }

    /// Writes the number to a saved game.
    ///
    /// - Parameter encoder: Where it goes.
    /// - Throws: `EncodingError` if it can't be written.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(index)
    }
}

/// The place of a model in the server's list, from 1, the map, to 255.
///
/// ```swift
/// state.model = .none  // nothing to see
/// ```
public struct ModelIndex: RawRepresentable, Sendable, Hashable, Codable {
    /// The place, or 0 for no model.
    public let rawValue: UInt8

    /// No model.
    public static let none = ModelIndex(rawValue: 0)

    /// The map itself, which is always the first model.
    public static let world = ModelIndex(rawValue: 1)

    /// The weapon that a player holds, which the client chooses by the player's skin (`#model`).
    public static let playerWeapon = ModelIndex(rawValue: 255)

    /// Creates an index.
    ///
    /// - Parameter rawValue: The place in the list.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }
}

/// The place of a sound in the server's list, from 1 to 255.
///
/// ```swift
/// state.sound = .none  // silence
/// ```
public struct SoundIndex: RawRepresentable, Sendable, Hashable, Codable {
    /// The place, or 0 for no sound.
    public let rawValue: UInt8

    /// No sound.
    public static let none = SoundIndex(rawValue: 0)

    /// Creates an index.
    ///
    /// - Parameter rawValue: The place in the list.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }
}
