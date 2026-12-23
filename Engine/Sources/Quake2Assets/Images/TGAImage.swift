// SPDX-License-Identifier: GPL-2.0-or-later
// LoadTGA of id's ref_gl/gl_image.c.
public import Quake2Foundation

/// A picture in full colour, which id uses for the sky.
///
/// ```swift
/// let sky = try TGAImage(bytes, name: "env/unit1_up.tga")
/// ```
public struct TGAImage: GameAsset, Hashable {
    /// The most pixels that three or four bytes of a packed picture can stand for.
    private static let longestRun = 128

    /// The width in pixels.
    public let width: Int

    /// The height in pixels.
    public let height: Int

    /// The red, green, blue and opacity of each pixel, row by row from the top.
    public let pixels: [SIMD4<UInt8>]

    /// Decodes a picture of type 2, which is plain, or type 10, which is packed.
    ///
    /// The file's rows go from the bottom to the top. A run can go on from one row to the next, and what lies past the
    /// end of the picture is left out, as in id's code.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` for another type or another number of bits, for which id's code threw the player
    ///   out of the game (bug B-3.7), or if the file ends too early (bug B-3.2).
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        var reader = BinaryReader(bytes, file: name, section: "header")
        let commentSize = Int(try reader.readInteger(as: UInt8.self))
        let colorMapType = try reader.readInteger(as: UInt8.self)
        let type = try reader.readInteger(as: UInt8.self)
        // The colour map's three numbers and the picture's place on a screen, which nothing uses.
        _ = try reader.readBytes(9)
        width = Int(try reader.readInteger(as: UInt16.self))
        height = Int(try reader.readInteger(as: UInt16.self))
        let bitCount = Int(try reader.readInteger(as: UInt8.self))
        _ = try reader.readInteger(as: UInt8.self)
        guard type == 2 || type == 10, colorMapType == 0, bitCount == 24 || bitCount == 32 else {
            throw reader.malformed("type \(type) with \(bitCount) bits is not a picture of 24 or 32 bits")
        }
        _ = try reader.readBytes(commentSize)
        let pixelSize = bitCount / 8
        let largestCount =
            type == 2 ? reader.remainingCount / pixelSize : reader.remainingCount / (pixelSize + 1) * Self.longestRun
        guard width > 0, height > 0, width * height <= largestCount else {
            throw reader.malformed("\(width) by \(height) pixels don't lie in the \(reader.remainingCount) bytes left")
        }
        let rows = try Self.rows(
            from: reader, count: width * height, pixelSize: pixelSize, isPacked: type == 10)
        var pixels: [SIMD4<UInt8>] = []
        pixels.reserveCapacity(rows.count)
        for row in (0..<height).reversed() { pixels.append(contentsOf: rows[row * width..<(row + 1) * width]) }
        self.pixels = pixels
    }

    /// Reads the pixels in the order of the file.
    ///
    /// - Parameters:
    ///   - source: A reader at the first pixel.
    ///   - count: The number of pixels.
    ///   - pixelSize: The size of a pixel in bytes, 3 or 4.
    ///   - isPacked: Whether the pixels are in runs.
    /// - Returns: The pixels, whose first row is the lowest.
    /// - Throws: `MalformedDataError` if the file ends first.
    private static func rows(
        from source: BinaryReader, count: Int, pixelSize: Int, isPacked: Bool
    ) throws(MalformedDataError) -> [SIMD4<UInt8>] {
        var reader = source
        var pixels: [SIMD4<UInt8>] = []
        pixels.reserveCapacity(count)
        while pixels.count < count {
            // The lowest seven bits of a packet's first byte are its length less one. The highest marks a run.
            let packet = isPacked ? try reader.readInteger(as: UInt8.self) : 0
            let length = min(Int(packet & 0x7F) + 1, count - pixels.count)
            if packet & 0x80 != 0 {
                let pixel = try Self.pixel(from: &reader, size: pixelSize)
                pixels.append(contentsOf: repeatElement(pixel, count: length))
            } else {
                for _ in 0..<length { pixels.append(try pixel(from: &reader, size: pixelSize)) }
            }
        }
        return pixels
    }

    /// Reads one pixel, whose bytes are blue, green, red and perhaps the opacity.
    ///
    /// - Parameters:
    ///   - reader: A reader at the pixel.
    ///   - size: The size of a pixel in bytes, 3 or 4.
    /// - Returns: The pixel. One without an opacity is opaque.
    /// - Throws: `MalformedDataError` if the file ends first.
    private static func pixel(
        from reader: inout BinaryReader, size: Int
    ) throws(MalformedDataError) -> SIMD4<UInt8> {
        let blue = try reader.readInteger(as: UInt8.self)
        let green = try reader.readInteger(as: UInt8.self)
        let red = try reader.readInteger(as: UInt8.self)
        return SIMD4(red, green, blue, size == 4 ? try reader.readInteger(as: UInt8.self) : 255)
    }
}
