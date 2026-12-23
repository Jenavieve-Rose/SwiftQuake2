// SPDX-License-Identifier: GPL-2.0-or-later
// miptex_t of id's qcommon/qfiles.h, and R_LoadWal of ref_soft/r_image.c.
public import Quake2Foundation

/// The texture of a wall, a floor or a ceiling (`miptex_t`), in four sizes.
///
/// ```swift
/// let texture = try WALTexture(bytes, name: "textures/e1u1/floor1_1.wal")
/// let halfSize = texture.levels[1]
/// ```
public struct WALTexture: GameAsset, Hashable {
    /// The number of sizes (`MIPLEVELS`).
    public static let levelCount = 4

    /// The number that the width and the height are multiples of. id's tool refuses other sizes.
    private static let sizeStep = 16

    /// The texture's own name, which isn't always that of its file.
    public let name: String

    /// The width in pixels of the largest size.
    public let width: Int

    /// The height in pixels of the largest size.
    public let height: Int

    /// The palette index of each pixel, row by row from the top: the whole texture, then a half, a quarter and an
    /// eighth of its width and height.
    public let levels: [[UInt8]]

    /// The name of the next texture in an animation, or `nil` for a still texture.
    ///
    /// Only id's map tools use it: a map has its own list.
    public let nextName: String?

    /// How a surface with the texture looks and feels, unless a map says otherwise.
    public let flags: SurfaceFlags

    /// What a brush with the texture is made of, unless a map says otherwise.
    public let contents: Contents

    /// The strength of the light that the texture gives, if it gives any.
    public let value: Int

    /// Decodes a texture.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if the sizes aren't multiples of 16 or the file doesn't hold all the pixels
    ///   (bug B-3.2).
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        let file = BinaryReader(bytes, file: name, section: "header")
        var header = file
        self.name = try header.readString(length: 32)
        width = Int(try header.readInteger(as: UInt32.self))
        height = Int(try header.readInteger(as: UInt32.self))
        guard width > 0, height > 0, width % Self.sizeStep == 0, height % Self.sizeStep == 0,
            width <= bytes.count, height <= bytes.count
        else { throw header.malformed("\(width) by \(height) pixels are not a texture's size") }
        var levels: [[UInt8]] = []
        for level in 0..<Self.levelCount {
            let offset = Int(try header.readInteger(as: UInt32.self))
            let count = (width >> level) * (height >> level)
            var pixels = try file.subreader(at: offset, count: count, section: "level \(level)")
            levels.append(Array(try pixels.readBytes(count)))
        }
        self.levels = levels
        let nextName = try header.readString(length: 32)
        self.nextName = nextName.isEmpty ? nil : nextName
        flags = SurfaceFlags(rawValue: try header.readInteger(as: Int32.self))
        contents = Contents(rawValue: try header.readInteger(as: Int32.self))
        value = Int(try header.readInteger(as: Int32.self))
    }
}
