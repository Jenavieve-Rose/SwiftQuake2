// SPDX-License-Identifier: GPL-2.0-or-later
// Draw_GetPalette of id's ref_soft/r_draw.c and ref_gl/gl_image.c.

/// The 256 colours that a picture's bytes stand for.
///
/// ```swift
/// let red = palette[Int(pixel)].x
/// ```
public struct Palette: Sendable, Hashable {
    /// The number of colours.
    public static let count = 256

    /// The size of a palette in a file, in bytes: a red, a green and a blue one for each colour.
    public static let byteCount = count * 3

    /// The index that means nothing is drawn, in pictures and sprites.
    public static let transparentIndex: UInt8 = 255

    /// The colours as red, green, blue and opacity.
    ///
    /// Every colour is opaque but the last, which has no opacity at all, as in id's `d_8to24table`.
    public let colors: [SIMD4<UInt8>]

    /// Creates a palette.
    ///
    /// - Parameter rgb: A red, a green and a blue byte for each of the 256 colours. Colours that are missing are black.
    public init(rgb: some Collection<UInt8>) {
        var colors = Array(repeating: SIMD4<UInt8>(0, 0, 0, 255), count: Self.count)
        for (index, byte) in rgb.prefix(Self.byteCount).enumerated() { colors[index / 3][index % 3] = byte }
        colors[Int(Self.transparentIndex)].w = 0
        self.colors = colors
    }

    /// Returns a colour.
    ///
    /// - Parameter index: The colour's number, from 0 to 255.
    /// - Returns: Its red, green, blue and opacity.
    public subscript(index: Int) -> SIMD4<UInt8> {
        colors[index]
    }
}
