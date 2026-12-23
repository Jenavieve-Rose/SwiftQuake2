// SPDX-License-Identifier: GPL-2.0-or-later
// The format of id's qcommon/qfiles.h, as cmodel.c of qcommon and the model.c files of both renderers read it.
public import Quake2Foundation

/// A map (`dheader_t`): its shape, its light, its tree and the text that describes the objects in it.
///
/// Every number in the file that points to something else is checked, so code that uses a map needs no checks of its
/// own (bugs B-3.6 and B-3.8). Numbers of 16 bits count to 65,535, where id's renderers stopped at 32,767 (bug B-3.9).
///
/// ```swift
/// let map = try BSPFile(bytes, name: "maps/base1.bsp")
/// let start = try map.entities().first { $0["classname"] == "info_player_start" }
/// ```
public struct BSPFile: GameAsset, Hashable {
    /// The number that every map of *Quake II* has after its first four bytes (`BSPVERSION`).
    public static let version: Int32 = 38

    /// The first four bytes of a map (`IDBSPHEADER`).
    static let magic = Array("IBSP".utf8)

    /// The file's name, for messages.
    public let name: String

    /// The checksum by which a server and a player find out that they have the same map.
    public let checksum: UInt32

    /// The text that describes the objects. ``entities()`` splits it.
    public let entityText: String

    /// The planes of the tree and of the brushes.
    public let planes: [Plane]

    /// The corners of the faces.
    public let vertices: [SIMD3<Float>]

    /// What can be seen from where, or `nil` for a map that was never worked out: everything can be seen then.
    public let visibility: BSPVisibility?

    /// The branches of the tree.
    public let nodes: [BSPNode]

    /// How textures lie on the surfaces.
    public let textures: [BSPTexture]

    /// The surfaces that are drawn.
    public let faces: [BSPFace]

    /// The light on the faces: a red, a green and a blue byte for each point 16 units apart.
    public let lighting: [UInt8]

    /// The leafs of the tree.
    ///
    /// The first is solid, and stands for everything outside.
    public let leafs: [BSPLeaf]

    /// The positions in ``faces`` of the faces in each leaf.
    public let leafFaces: [UInt16]

    /// The positions in ``brushes`` of the brushes in each leaf.
    public let leafBrushes: [UInt16]

    /// The lines between two corners.
    public let edges: [BSPEdge]

    /// The positions in ``edges`` of the edges around each face.
    ///
    /// A negative one is walked from its end to its start.
    public let surfaceEdges: [Int32]

    /// The map itself, then its doors, lifts and other parts that move.
    public let models: [BSPModel]

    /// The solid shapes that things collide with.
    public let brushes: [BSPBrush]

    /// The sides of the brushes.
    public let brushSides: [BSPBrushSide]

    /// The areas that doors divide the map into.
    public let areas: [BSPArea]

    /// The doors between the areas.
    public let areaPortals: [BSPAreaPortal]

    /// Reads a map and checks it.
    ///
    /// - Parameters:
    ///   - bytes: The whole file.
    ///   - name: Its name, for errors.
    /// - Throws: `MalformedDataError` for the first thing that is wrong.
    public init(_ bytes: [UInt8], name: String) throws(MalformedDataError) {
        let lumps = try BSPLumpReader(bytes, name: name)
        self.name = name
        checksum = MD4.checksum(of: bytes)
        entityText = String(latin1Until0: try lumps.bytes(of: .entities))
        planes = try lumps.records(of: .planes) { reader throws(MalformedDataError) in try Plane(&reader) }
        vertices = try lumps.records(of: .vertices) { reader throws(MalformedDataError) in try reader.readVector() }
        let visibilityReader = lumps.reader(for: .visibility)
        visibility = visibilityReader.remainingCount == 0 ? nil : try BSPVisibility(visibilityReader)
        nodes = try lumps.records(of: .nodes) { reader throws(MalformedDataError) in try BSPNode(&reader) }
        textures = try lumps.records(of: .textures) { reader throws(MalformedDataError) in try BSPTexture(&reader) }
        faces = try lumps.records(of: .faces) { reader throws(MalformedDataError) in try BSPFace(&reader) }
        lighting = Array(try lumps.bytes(of: .lighting))
        leafs = try lumps.records(of: .leafs) { reader throws(MalformedDataError) in try BSPLeaf(&reader) }
        leafFaces = try lumps.integers(of: .leafFaces)
        leafBrushes = try lumps.integers(of: .leafBrushes)
        edges = try lumps.records(of: .edges) { reader throws(MalformedDataError) in try BSPEdge(&reader) }
        surfaceEdges = try lumps.integers(of: .surfaceEdges)
        models = try lumps.records(of: .models) { reader throws(MalformedDataError) in try BSPModel(&reader) }
        brushes = try lumps.records(of: .brushes) { reader throws(MalformedDataError) in try BSPBrush(&reader) }
        brushSides = try lumps.records(of: .brushSides) { reader throws(MalformedDataError) in
            try BSPBrushSide(&reader)
        }
        areas = try lumps.records(of: .areas) { reader throws(MalformedDataError) in try BSPArea(&reader) }
        areaPortals = try lumps.records(of: .areaPortals) { reader throws(MalformedDataError) in
            try BSPAreaPortal(&reader)
        }
        try validate(lumps)
    }

    /// Splits the text that describes the objects.
    ///
    /// - Returns: The objects in the order of the text. The first is the map itself, `worldspawn`.
    /// - Throws: `MalformedDataError` if the text isn't a list of keys and values in braces.
    public func entities() throws(MalformedDataError) -> [MapEntity] {
        try MapEntity.list(in: entityText, file: name)
    }

    /// Returns the pictures of a texture's animation.
    ///
    /// - Parameter texture: The position in ``textures`` of the picture to begin with.
    /// - Returns: The positions of all the pictures in the order in which they are shown, `texture` first. A still
    ///   texture has only itself.
    public func animation(from texture: Int) -> [Int] {
        var pictures = [texture]
        var next = textures[texture].next
        while let picture = next, picture != texture {
            pictures.append(picture)
            next = textures[picture].next
        }
        return pictures
    }
}
