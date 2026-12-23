// SPDX-License-Identifier: GPL-2.0-or-later
// vid.colormap and vid.alphamap of id's ref_soft/r_main.c, and gl_state.d_16to8table of ref_gl/gl_image.c.
public import Quake2Foundation

/// The game's palette, and the tables that shade and mix its colours without leaving it (`pics/colormap.pcx`).
///
/// ```swift
/// let shaded = colorMap.shade(pixel, row: 32)
/// ```
public struct ColorMap: GameAsset, Hashable {
    /// The number of rows for light, from the brightest to the darkest.
    public static let lightRowCount = 64

    /// The file's name in the game.
    public static let fileName = "pics/colormap.pcx"

    /// The game's palette, which every picture is drawn with.
    public let palette: Palette

    /// The table of the software renderer: 64 rows of 256 for light, then 256 rows of 256 for mixing.
    public let table: [UInt8]

    /// Reads the picture that holds the tables.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if the picture can't be decoded or isn't 256 by 320 pixels.
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        let picture = try PCXImage(bytes, name: name)
        guard picture.width == Palette.count, picture.height == Self.lightRowCount + Palette.count else {
            let reason = "it has \(picture.width) by \(picture.height) pixels and not 256 by 320"
            throw MalformedDataError(file: name, section: "header", offset: 8, reason: .invalid(reason))
        }
        palette = picture.palette
        table = picture.pixels
    }

    /// Returns a colour under a light.
    ///
    /// - Parameters:
    ///   - color: The colour's number.
    ///   - row: How dark it is, from 0 to 63.
    /// - Returns: The number of the nearest colour in the palette.
    public func shade(_ color: UInt8, row: Int) -> UInt8 {
        table[row * Palette.count + Int(color)]
    }

    /// Returns the mix of two colours, two thirds of the first and one third of the second (`vid.alphamap`).
    ///
    /// - Parameters:
    ///   - first: The number of the colour that gives two thirds.
    ///   - second: The number of the colour that gives a third.
    /// - Returns: The number of the nearest colour in the palette.
    public func blend(_ first: UInt8, _ second: UInt8) -> UInt8 {
        table[(Self.lightRowCount + Int(first)) * Palette.count + Int(second)]
    }
}

/// The nearest colour in the palette for each colour of 16 bits (`pics/16to8.dat`).
///
/// ```swift
/// let index = table.index(red: 31, green: 63, blue: 31)
/// ```
public struct InverseColorTable: GameAsset, Hashable {
    /// The file's name in the game.
    public static let fileName = "pics/16to8.dat"

    /// The number of colours of 16 bits.
    private static let count = 0x1_0000

    /// The palette's index for each colour, with red in the lowest five bits and blue in the highest.
    private let indexes: [UInt8]

    /// Reads the table.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if there are fewer than 65,536 bytes.
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        var reader = BinaryReader(bytes, file: name, section: "table")
        indexes = Array(try reader.readBytes(Self.count))
    }

    /// Returns the nearest colour in the palette.
    ///
    /// - Parameters:
    ///   - red: The red part, from 0 to 31.
    ///   - green: The green part, from 0 to 63.
    ///   - blue: The blue part, from 0 to 31.
    /// - Returns: The colour's number.
    public func index(red: Int, green: Int, blue: Int) -> UInt8 {
        indexes[red | green << 5 | blue << 11]
    }
}
