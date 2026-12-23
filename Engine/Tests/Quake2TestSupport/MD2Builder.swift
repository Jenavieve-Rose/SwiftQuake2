// SPDX-License-Identifier: GPL-2.0-or-later

/// A builder of models, valid or damaged on purpose.
///
/// A new builder holds one triangle in two frames, with a skin, a strip and nothing wrong. A test then changes one
/// number of the header or one byte of a part.
///
/// ```swift
/// var builder = MD2Builder()
/// builder.header[.vertexCount] = 0
/// #expect(throws: MalformedDataError.self) { try MD2Model(builder.bytes, name: "test.md2") }
/// ```
public struct MD2Builder: Sendable {
    /// The numbers in the header after the magic, in id's order.
    public enum Field: Int, CaseIterable, Sendable {
        /// The version, which is 8.
        case version

        /// The width of the skins.
        case skinWidth

        /// The height of the skins.
        case skinHeight

        /// The size of a frame in bytes.
        case frameSize

        /// The number of skins.
        case skinCount

        /// The number of corners in a frame.
        case vertexCount

        /// The number of places in the skin.
        case coordinateCount

        /// The number of triangles.
        case triangleCount

        /// The number of integers in the list of strips and fans.
        case commandCount

        /// The number of frames.
        case frameCount

        /// Where the skins start.
        case skinOffset

        /// Where the places in the skin start.
        case coordinateOffset

        /// Where the triangles start.
        case triangleOffset

        /// Where the frames start.
        case frameOffset

        /// Where the strips and fans start.
        case commandOffset

        /// Where the file ends.
        case endOffset
    }

    /// The first four bytes.
    public var magic = "IDP2"

    /// The numbers of the header that differ from the right ones.
    public var header: [Field: Int32] = [:]

    /// The skins, the places in the skin, the triangles, the frames, and the strips and fans.
    public var parts: [[UInt8]]

    /// Creates a model of one triangle.
    public init() {
        var skins = ByteBuilder()
        skins.append(text: "models/test/skin.pcx", paddedTo: 64)
        var coordinates = ByteBuilder()
        coordinates.append(shorts: [0, 0, 32, 0, 0, 16])
        var triangles = ByteBuilder()
        triangles.append(shorts: [0, 1, 2, 2, 1, 0])
        var frames = ByteBuilder()
        for index in 0..<2 {
            frames.append(floats: [0.5, 1, 2, -10, 0, Float(index)])
            frames.append(text: "stand\(index)", paddedTo: 16)
            frames.append(bytes: [0, 0, 0, 5, 255, 0, 0, 161, 0, 128, UInt8(index), 0])
        }
        var commands = ByteBuilder()
        commands.append(Int32(-3))
        for (vertex, place) in [(Float(0), Float(0)), (1, 0), (0, 1)].enumerated() {
            commands.append(floats: [place.0, place.1])
            commands.append(Int32(vertex))
        }
        commands.append(Int32(0))
        parts = [skins, coordinates, triangles, frames, commands].map(\.bytes)
    }

    /// The model as it is on the disk.
    ///
    /// - Complexity: O(*n*), where *n* is the size of the model.
    public var bytes: [UInt8] {
        var offsets = [Int32(68)]
        for part in parts { offsets.append((offsets.last ?? 0) + Int32(part.count)) }
        let numbers: [Int32] = [8, 32, 16, 52, 1, 3, 3, 1, 11, 2] + offsets
        var file = ByteBuilder()
        file.append(text: magic)
        for field in Field.allCases { file.append(header[field] ?? numbers[field.rawValue]) }
        for part in parts { file.append(bytes: part) }
        return file.bytes
    }
}
