// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2FileSystem
import Quake2Foundation

/// The kinds of files that hold the game's content, by their extensions.
///
/// ```swift
/// AssetKind(fileName: "maps/base1.bsp")  // .map
/// ```
public enum AssetKind: String, CaseIterable, Sendable {
    /// A map.
    case map = "bsp"

    /// A picture with a palette.
    case picture = "pcx"

    /// A texture.
    case texture = "wal"

    /// A picture in full colour.
    case sky = "tga"

    /// A model.
    case model = "md2"

    /// A sprite.
    case sprite = "sp2"

    /// A sound.
    case sound = "wav"

    /// A film.
    case cinematic = "cin"

    /// A music track.
    case music = "ogg"

    /// Finds the kind of a file.
    ///
    /// - Parameter fileName: The file's name. Upper and lower case are the same.
    public init?(fileName: String) {
        guard let dot = fileName.lastIndex(of: ".") else { return nil }
        self.init(rawValue: fileName[fileName.index(after: dot)...].lowercased())
    }

    /// Decodes a file and says what is in it.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Returns: The numbers that matter for the kind, in one line.
    /// - Throws: `MalformedDataError` if the file is damaged.
    func summary(of bytes: [UInt8], name: String) throws(MalformedDataError) -> String {
        switch self {
        case .map:
            let map = try BSPFile(bytes, name: name)
            return "\(map.faces.count) faces, \(map.leafs.count) leafs, \(map.brushes.count) brushes, "
                + "\(map.models.count) models, \(map.textures.count) texture placements"
        case .picture:
            let picture = try PCXImage(bytes, name: name)
            return "\(picture.width) by \(picture.height) pixels"
        case .texture:
            let texture = try WALTexture(bytes, name: name)
            let next = texture.nextName.map { ", then \($0)" } ?? ""
            return "\(texture.width) by \(texture.height) pixels, flags \(texture.flags.rawValue), "
                + "contents \(texture.contents.rawValue), value \(texture.value)\(next)"
        case .sky:
            let picture = try TGAImage(bytes, name: name)
            return "\(picture.width) by \(picture.height) pixels"
        case .model:
            let model = try MD2Model(bytes, name: name)
            return "\(model.frames.count) frames, \(model.frames[0].vertices.count) vertices, "
                + "\(model.triangles.count) triangles, \(model.skins.count) skins"
        case .sprite:
            return "\(try SP2Sprite(bytes, name: name).frames.count) frames"
        case .sound:
            let sound = try WAVSound(bytes, name: name)
            let loop = sound.loopStart.map { ", loops from \($0)" } ?? ""
            return "\(sound.samples.count) samples at \(sound.rate) Hz\(loop)"
        case .cinematic:
            return try Self.filmSummary(of: bytes, name: name)
        case .music:
            let track = try VorbisStream(bytes, name: name)
            return "\(track.sampleCount) samples at \(track.sampleRate) Hz, \(track.channelCount) channels"
        }
    }

    /// Plays a film to its end and says what is in it.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Returns: The film's size and length.
    /// - Throws: `MalformedDataError` if a frame is damaged.
    private static func filmSummary(of bytes: [UInt8], name: String) throws(MalformedDataError) -> String {
        var film = try CINStream(bytes, name: name)
        while try film.nextFrame() != nil {}
        let sound = film.soundFormat.map { ", sound at \($0.rate) Hz" } ?? ", silent"
        return "\(film.frameCount) frames of \(film.width) by \(film.height) pixels\(sound)"
    }
}
