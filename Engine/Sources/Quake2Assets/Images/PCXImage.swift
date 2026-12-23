// SPDX-License-Identifier: GPL-2.0-or-later
// pcx_t of id's qcommon/qfiles.h, and LoadPCX of ref_soft/r_image.c and ref_gl/gl_image.c.
public import Quake2Foundation

/// A picture with a palette of its own (`pcx_t`): the menus, the status bar, the skins and the console font.
///
/// ```swift
/// let font = try PCXImage(bytes, name: "pics/conchars.pcx")
/// let color = font.palette[Int(font.pixels[0])]
/// ```
public struct PCXImage: GameAsset, Hashable {
    /// The largest width of a picture that the engine takes.
    public static let maximumWidth = 640

    /// The largest height of a picture that the engine takes.
    public static let maximumHeight = 480

    /// The size of the header in bytes.
    private static let headerSize = 128

    /// The width in pixels.
    public let width: Int

    /// The height in pixels.
    public let height: Int

    /// The palette index of each pixel, row by row from the top.
    public let pixels: [UInt8]

    /// The colours at the end of the file.
    ///
    /// The game draws with the ones of `pics/colormap.pcx` instead.
    public let palette: Palette

    /// Decodes a picture.
    ///
    /// A run may go on past the end of its row, and what is too much is left out, as in id's code. Past the end of the
    /// picture id's code wrote into other memory (bug B-3.1).
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if this isn't a picture with 256 colours of at most 640 by 480 pixels, or if the
    ///   file ends too early.
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        var header = BinaryReader(bytes, file: name, section: "header")
        // The maker, the version, the encoding and the bits for each pixel.
        guard try header.readBytes(4).elementsEqual([10, 5, 1, 8]) else {
            throw header.malformed("it is not a PCX picture with 256 colours")
        }
        try header.seek(to: 8)
        width = Int(try header.readInteger(as: UInt16.self)) + 1
        height = Int(try header.readInteger(as: UInt16.self)) + 1
        guard width <= Self.maximumWidth, height <= Self.maximumHeight else {
            throw header.malformed("\(width) by \(height) pixels are too many")
        }
        guard bytes.count >= Self.headerSize, bytes.count >= Palette.byteCount else {
            throw header.malformed("there is no room for the palette")
        }
        palette = Palette(rgb: bytes.suffix(Palette.byteCount))
        pixels = try Self.pixels(in: bytes, width: width, height: height, name: name)
    }

    /// Unpacks the pixels.
    ///
    /// - Parameters:
    ///   - bytes: The whole file, longer than its header.
    ///   - width: The width in pixels.
    ///   - height: The height in pixels.
    ///   - name: The file's name.
    /// - Returns: The pixels, row by row.
    /// - Throws: `MalformedDataError` if the file ends first or a run leaves the picture.
    private static func pixels(
        in bytes: [UInt8], width: Int, height: Int, name: String
    ) throws(MalformedDataError) -> [UInt8] {
        var pixels: [UInt8] = []
        pixels.reserveCapacity(width * height)
        var position = headerSize
        var rowEnd = width
        while pixels.count < width * height {
            // A byte with its two highest bits set is the length of a run, and the pixel follows.
            guard position < bytes.count else { throw malformed("the pixels end too early", name, position) }
            var pixel = bytes[position]
            var count = 1
            position += 1
            if pixel >= 0xC0 {
                guard position < bytes.count else { throw malformed("a run has no pixel", name, position) }
                count = Int(pixel & 0x3F)
                pixel = bytes[position]
                position += 1
            }
            if count > rowEnd - pixels.count {
                guard pixels.count + count <= width * height else {
                    throw malformed("a run leaves the picture", name, position)
                }
                count = rowEnd - pixels.count
            }
            pixels.append(contentsOf: repeatElement(pixel, count: count))
            if pixels.count == rowEnd { rowEnd += width }
        }
        return pixels
    }

    /// Returns an error about the pixels.
    ///
    /// - Parameters:
    ///   - reason: What is wrong.
    ///   - name: The file's name.
    ///   - position: The place in the file.
    /// - Returns: The error.
    private static func malformed(_ reason: String, _ name: String, _ position: Int) -> MalformedDataError {
        MalformedDataError(file: name, section: "pixels", offset: position, reason: .invalid(reason))
    }
}
