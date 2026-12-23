// SPDX-License-Identifier: GPL-2.0-or-later
public import Quake2Foundation

/// Something that is made from the bytes of one of id's files: a map, a picture, a model or a sound.
///
/// An asset is a value that holds what it needs and nothing of the file, so any part of the engine can have it.
/// Making one checks every count and offset before it is used. A file with a wrong one gives no asset at all, but an
/// error that names the place (bugs B-3.1 to B-3.8).
///
/// ```swift
/// let texture = try WALTexture(bytes, name: "textures/e1u1/floor1_1.wal")
/// ```
public protocol GameAsset: Sendable, Equatable {
    /// Decodes a file.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if the file isn't what its format says.
    init(_ bytes: [UInt8], name: String) throws(MalformedDataError)
}
