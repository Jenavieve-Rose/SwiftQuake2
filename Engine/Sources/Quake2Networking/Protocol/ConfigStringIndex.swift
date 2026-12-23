// SPDX-License-Identifier: GPL-2.0-or-later
// The CS_ numbers of id's game/q_shared.h.
import Quake2Foundation

/// The place of a text in the list that a server sends to every client, from 0 to 2,079 (`CS_`).
///
/// ```swift
/// let name = texts[.model(entity.model)]
/// ```
public struct ConfigStringIndex: RawRepresentable, Sendable, Hashable {
    /// The place.
    public let rawValue: Int

    /// How many texts there are (`MAX_CONFIGSTRINGS`).
    public static let count = 2080

    /// Creates an index if there is such a place.
    ///
    /// - Parameter rawValue: The place.
    public init?(rawValue: Int) {
        guard 0..<Self.count ~= rawValue else { return nil }
        self.rawValue = rawValue
    }

    /// Creates an index that is known to be right.
    ///
    /// - Parameter rawValue: The place.
    private init(known rawValue: Int) {
        self.rawValue = rawValue
    }

    /// Reads an index.
    ///
    /// - Parameter message: The message.
    /// - Throws: `MalformedDataError` if there is no such place, or the message ends first.
    init(from message: inout MessageReader) throws(MalformedDataError) {
        let number = Int(try message.readInteger(as: Int16.self))
        guard let index = ConfigStringIndex(rawValue: number) else {
            throw message.malformed("there is no config string \(number)")
        }
        self = index
    }

    /// What the map calls itself (`CS_NAME`).
    public static let mapName = ConfigStringIndex(known: 0)

    /// The number of the music (`CS_CDTRACK`).
    public static let music = ConfigStringIndex(known: 1)

    /// The name of the sky (`CS_SKY`).
    public static let sky = ConfigStringIndex(known: 2)

    /// The axis that the sky turns around (`CS_SKYAXIS`).
    public static let skyAxis = ConfigStringIndex(known: 3)

    /// How fast the sky turns (`CS_SKYROTATE`).
    public static let skyRotation = ConfigStringIndex(known: 4)

    /// The program of the status bar, which takes up to 24 places (`CS_STATUSBAR`).
    public static let statusBar = ConfigStringIndex(known: 5)

    /// How well players can steer in the air (`CS_AIRACCEL`).
    public static let airAcceleration = ConfigStringIndex(known: 29)

    /// How many can play (`CS_MAXCLIENTS`).
    public static let playerLimit = ConfigStringIndex(known: 30)

    /// The checksum of the map, for clients with another map of the same name (`CS_MAPCHECKSUM`).
    public static let mapChecksum = ConfigStringIndex(known: 31)

    /// The first place of the models (`CS_MODELS`).
    private static let models = 32

    /// The first place of the sounds (`CS_SOUNDS`).
    private static let sounds = 288

    /// The first place of the pictures (`CS_IMAGES`).
    private static let images = 544

    /// The first place of the lights that flicker (`CS_LIGHTS`).
    private static let lightStyles = 800

    /// The first place of the names of things to carry (`CS_ITEMS`).
    private static let items = 1056

    /// The first place of the players' names and skins (`CS_PLAYERSKINS`).
    private static let playerSkins = 1312

    /// The first place of the texts that a game uses as it likes (`CS_GENERAL`).
    private static let generalTexts = 1568

    /// The name of a model.
    ///
    /// - Parameter index: The model.
    /// - Returns: The text's place.
    public static func model(_ index: ModelIndex) -> ConfigStringIndex {
        ConfigStringIndex(known: models + Int(index.rawValue))
    }

    /// The name of a sound.
    ///
    /// - Parameter index: The sound.
    /// - Returns: The text's place.
    public static func sound(_ index: SoundIndex) -> ConfigStringIndex {
        ConfigStringIndex(known: sounds + Int(index.rawValue))
    }

    /// The name of a picture.
    ///
    /// - Parameter index: The picture's number.
    /// - Returns: The text's place.
    public static func image(_ index: UInt8) -> ConfigStringIndex {
        ConfigStringIndex(known: images + Int(index))
    }

    /// The pattern of a light that flickers.
    ///
    /// - Parameter index: The light's number.
    /// - Returns: The text's place.
    public static func lightStyle(_ index: UInt8) -> ConfigStringIndex {
        ConfigStringIndex(known: lightStyles + Int(index))
    }

    /// The name of something to carry.
    ///
    /// - Parameter index: The thing's number.
    /// - Returns: The text's place.
    public static func item(_ index: UInt8) -> ConfigStringIndex {
        ConfigStringIndex(known: items + Int(index))
    }

    /// The name and the skin of a player.
    ///
    /// - Parameter index: The player's number, from 0.
    /// - Returns: The text's place, or `nil` if there can't be such a player.
    public static func playerSkin(_ index: Int) -> ConfigStringIndex? {
        0..<MessageLimits.playerCount ~= index ? ConfigStringIndex(known: playerSkins + index) : nil
    }

    /// A text that the game uses as it likes.
    ///
    /// - Parameter index: The text's number, from 0 to 511.
    /// - Returns: The text's place, or `nil` if there is none.
    public static func general(_ index: Int) -> ConfigStringIndex? {
        index < 0 ? nil : ConfigStringIndex(rawValue: generalTexts + index)
    }
}
