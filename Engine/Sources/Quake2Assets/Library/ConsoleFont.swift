// SPDX-License-Identifier: GPL-2.0-or-later
// Draw_InitLocal and Draw_Char of id's ref_soft/r_draw.c.
public import Quake2Foundation

/// The font of the console, the menus and the messages: 256 characters in one picture.
///
/// Characters from 128 on are the same as those before, in green.
///
/// ```swift
/// let font = try ConsoleFont(picture, name: ConsoleFont.fileName)
/// if let place = ConsoleFont.place(of: UInt8(ascii: "Q")) { copy(font.picture, from: place) }
/// ```
public struct ConsoleFont: Sendable, Hashable {
    /// The width and the height of a character in pixels.
    public static let characterSize = 8

    /// The number of characters in a row of the picture, and of its rows.
    private static let charactersPerRow = 16

    /// The file with the font.
    public static let fileName = AssetName.picture("conchars")

    /// The picture.
    ///
    /// Pixels of the colour 255 are clear.
    public let picture: PCXImage

    /// Takes the font from its picture.
    ///
    /// - Parameters:
    ///   - picture: The picture.
    ///   - name: Its file's name, for errors.
    /// - Throws: `MalformedDataError` if it isn't 128 pixels wide and high. id's software renderer then read past its
    ///   end (bug B-3.1).
    public init(_ picture: PCXImage, name: String) throws(MalformedDataError) {
        let size = Self.characterSize * Self.charactersPerRow
        guard picture.width == size, picture.height == size else {
            throw BinaryReader([], file: name, section: "header")
                .malformed("a font of \(picture.width) by \(picture.height) pixels should have \(size) by \(size)")
        }
        self.picture = picture
    }

    /// Returns the place of a character in the picture.
    ///
    /// - Parameter character: The character.
    /// - Returns: The column and the row of its upper left pixel, or `nil` for the two blanks, which aren't drawn.
    public static func place(of character: UInt8) -> SIMD2<Int>? {
        // A space, and the same in green.
        guard character & 0x7F != 0x20 else { return nil }
        return SIMD2(Int(character) % charactersPerRow, Int(character) / charactersPerRow) &* characterSize
    }
}
