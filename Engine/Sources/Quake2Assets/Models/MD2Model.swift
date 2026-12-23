// SPDX-License-Identifier: GPL-2.0-or-later
// dmdl_t and its parts in id's qcommon/qfiles.h, and Mod_LoadAliasModel of ref_soft/r_model.c.
public import Quake2Foundation

/// A monster, a weapon, an item or a player: triangles whose corners move from frame to frame (`dmdl_t`).
///
/// ```swift
/// let soldier = try MD2Model(bytes, name: "models/monsters/soldier/tris.md2")
/// let point = soldier.frames[0].position(of: 12)
/// ```
public struct MD2Model: GameAsset, Hashable {
    /// The corners of a triangle.
    public struct Triangle: Sendable, Hashable {
        /// The positions of the corners in a frame's ``Frame/vertices``.
        public let vertices: SIMD3<UInt16>

        /// The positions of the corners in ``MD2Model/textureCoordinates``.
        public let textureCoordinates: SIMD3<UInt16>
    }

    /// A corner in a frame (`dtrivertx_t`).
    public struct Vertex: Sendable, Hashable {
        /// The place within the frame's box, from 0 to 255 in each direction.
        public let position: SIMD3<UInt8>

        /// The number of the normal among id's 162 directions.
        public let normal: UInt8
    }

    /// The model at one moment (`daliasframe_t`).
    public struct Frame: Sendable, Hashable {
        /// The name, such as `run3`.
        public let name: String

        /// The size of one step of a vertex's position.
        public let scale: SIMD3<Float>

        /// The corner of the frame's box with the smallest coordinates.
        public let translation: SIMD3<Float>

        /// The corners of the triangles.
        public let vertices: [Vertex]

        /// Returns where a corner is.
        ///
        /// - Parameter vertex: The corner's position in ``vertices``.
        /// - Returns: The place in the model's own space.
        public func position(of vertex: Int) -> SIMD3<Float> {
            SIMD3<Float>(vertices[vertex].position) * scale + translation
        }
    }

    /// Triangles that share corners, in the order in which OpenGL took them (`glcmds`).
    public struct DrawCommand: Sendable, Hashable {
        /// A corner of a strip or a fan.
        public struct Vertex: Sendable, Hashable {
            /// The place in the skin, from 0 to 1 across and down.
            public let textureCoordinates: SIMD2<Float>

            /// The position of the corner in a frame's ``Frame/vertices``.
            public let vertex: Int
        }

        /// A Boolean value that indicates whether all the triangles share the first corner.
        ///
        /// If not, each shares its first two with the one before it.
        public let isFan: Bool

        /// The corners.
        public let vertices: [Vertex]
    }

    /// The most corners that a frame may have (`MAX_VERTS`).
    public static let maximumVertexCount = 2048

    /// The most skins that a model may have (`MAX_MD2SKINS`).
    public static let maximumSkinCount = 32

    /// The number of directions that a normal can have (`NUMVERTEXNORMALS`).
    public static let normalCount = 162

    /// The width of the skins in pixels.
    public let skinWidth: Int

    /// The height of the skins in pixels.
    public let skinHeight: Int

    /// The names of the pictures that the model can be drawn with, with their folders.
    public let skins: [String]

    /// The places in the skin, in pixels.
    public let textureCoordinates: [SIMD2<Int16>]

    /// The triangles.
    public let triangles: [Triangle]

    /// The frames of all animations, one after the other.
    public let frames: [Frame]

    /// The same triangles as strips and fans.
    public let drawCommands: [DrawCommand]

    /// Decodes a model.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` if this isn't a model of version 8, has too much or too little of something, or
    ///   points to something that isn't there (bug B-3.3).
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        let file = BinaryReader(bytes, file: name, section: "header")
        let header = try MD2Header(file)
        skinWidth = header.skinWidth
        skinHeight = header.skinHeight
        skins = try header.skins.records(in: file) { reader throws(MalformedDataError) in
            try reader.readString(length: MD2Header.skinNameSize)
        }
        textureCoordinates = try header.textureCoordinates.records(in: file) { reader throws(MalformedDataError) in
            let column = try reader.readInteger(as: Int16.self)
            return SIMD2(column, try reader.readInteger(as: Int16.self))
        }
        let vertexCount = header.vertexCount
        let coordinateCount = textureCoordinates.count
        triangles = try header.triangles.records(in: file) { reader throws(MalformedDataError) in
            let triangle = Triangle(
                vertices: try reader.readCorners(), textureCoordinates: try reader.readCorners())
            guard triangle.vertices.max() < vertexCount, triangle.textureCoordinates.max() < coordinateCount else {
                throw reader.malformed("a triangle has a corner that isn't there")
            }
            return triangle
        }
        frames = try header.frames.records(in: file) { reader throws(MalformedDataError) in
            try Frame(&reader, vertexCount: vertexCount)
        }
        drawCommands = try DrawCommand.list(in: header.drawCommands.reader(in: file), vertexCount: vertexCount)
    }
}

extension BinaryReader {
    /// Reads the numbers of a triangle's three corners.
    ///
    /// - Returns: The numbers.
    /// - Throws: `MalformedDataError` if the data ends first.
    fileprivate mutating func readCorners() throws(MalformedDataError) -> SIMD3<UInt16> {
        let first = try readInteger(as: UInt16.self)
        let second = try readInteger(as: UInt16.self)
        return SIMD3(first, second, try readInteger(as: UInt16.self))
    }
}

extension MD2Model.Frame {
    /// Reads a frame.
    ///
    /// - Parameters:
    ///   - reader: A reader at the frame.
    ///   - vertexCount: The number of corners.
    /// - Throws: `MalformedDataError` if the data ends first or there is no such normal.
    fileprivate init(_ reader: inout BinaryReader, vertexCount: Int) throws(MalformedDataError) {
        scale = try reader.readVector()
        translation = try reader.readVector()
        name = try reader.readString(length: 16)
        let bytes = Array(try reader.readBytes(vertexCount * 4))
        var vertices: [MD2Model.Vertex] = []
        vertices.reserveCapacity(vertexCount)
        for start in stride(from: 0, to: bytes.count, by: 4) {
            guard bytes[start + 3] < MD2Model.normalCount else {
                throw reader.malformed("corner \(start / 4) has the normal \(bytes[start + 3])")
            }
            let position = SIMD3(bytes[start], bytes[start + 1], bytes[start + 2])
            vertices.append(MD2Model.Vertex(position: position, normal: bytes[start + 3]))
        }
        self.vertices = vertices
    }
}

extension MD2Model.DrawCommand {
    /// Reads the strips and fans.
    ///
    /// - Parameters:
    ///   - source: A reader for the whole list.
    ///   - vertexCount: The number of corners in a frame.
    /// - Returns: The strips and fans up to the zero that ends the list, or up to the list's end if it is empty.
    /// - Throws: `MalformedDataError` if the zero is missing or a corner isn't there.
    fileprivate static func list(
        in source: BinaryReader, vertexCount: Int
    ) throws(MalformedDataError) -> [MD2Model.DrawCommand] {
        var reader = source
        var commands: [MD2Model.DrawCommand] = []
        guard reader.remainingCount > 0 else { return commands }
        while true {
            // A strip's length is above zero and a fan's below.
            let length = Int(try reader.readInteger(as: Int32.self))
            if length == 0 { return commands }
            guard length.magnitude <= reader.remainingCount / 12 else {
                throw reader.malformed("there is no room for \(length.magnitude) corners")
            }
            var vertices: [Vertex] = []
            for _ in 0..<length.magnitude {
                let across = try reader.readFloat()
                let place = SIMD2(across, try reader.readFloat())
                let vertex = Int(try reader.readInteger(as: Int32.self))
                guard (0..<vertexCount).contains(vertex) else {
                    throw reader.malformed("there is no corner \(vertex)")
                }
                vertices.append(Vertex(textureCoordinates: place, vertex: vertex))
            }
            commands.append(MD2Model.DrawCommand(isFan: length < 0, vertices: vertices))
        }
    }
}
