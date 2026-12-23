// SPDX-License-Identifier: GPL-2.0-or-later
// dsprite_t of id's qcommon/qfiles.h, and Mod_LoadSpriteModel of ref_soft/r_model.c.
public import Quake2Foundation

/// A flat picture that always faces the player, such as an explosion (`dsprite_t`).
///
/// ```swift
/// let explosion = try SP2Sprite(bytes, name: "sprites/s_explod.sp2")
/// ```
public struct SP2Sprite: GameAsset, Hashable {
    /// A picture of the animation (`dsprframe_t`).
    public struct Frame: Sendable, Hashable {
        /// The width in units of the map.
        public let width: Int

        /// The height in units of the map.
        public let height: Int

        /// The point of the picture that lies at the sprite's place, from the lower left corner.
        public let origin: SIMD2<Int32>

        /// The name of the picture, with its folder.
        public let picture: String
    }

    /// The first four bytes of a sprite (`IDSPRITEHEADER`).
    private static let magic = Array("IDS2".utf8)

    /// The version of every sprite of *Quake II* (`SPRITE_VERSION`).
    private static let version: Int32 = 2

    /// The size of a frame in bytes.
    private static let frameSize = 80

    /// The most frames that a sprite may have.
    public static let maximumFrameCount = MD2Model.maximumSkinCount

    /// The pictures in the order in which they are shown.
    public let frames: [Frame]

    /// Decodes a sprite.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if this isn't a sprite of version 2 with 1 to 32 frames, or if the file ends too
    ///   early (bug B-3.3).
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        var reader = BinaryReader(bytes, file: name, section: "header")
        guard try reader.readBytes(Self.magic.count).elementsEqual(Self.magic),
            try reader.readInteger(as: Int32.self) == Self.version
        else { throw reader.malformed("it is not a sprite of version \(Self.version)") }
        let count = Int(try reader.readInteger(as: Int32.self))
        guard (1...Self.maximumFrameCount).contains(count), count <= reader.remainingCount / Self.frameSize else {
            throw reader.malformed("there can't be \(count) frames")
        }
        var frames: [Frame] = []
        for _ in 0..<count {
            let width = Int(try reader.readInteger(as: Int32.self))
            let height = Int(try reader.readInteger(as: Int32.self))
            let across = try reader.readInteger(as: Int32.self)
            let origin = SIMD2(across, try reader.readInteger(as: Int32.self))
            frames.append(
                Frame(width: width, height: height, origin: origin, picture: try reader.readString(length: 64)))
        }
        self.frames = frames
    }
}
