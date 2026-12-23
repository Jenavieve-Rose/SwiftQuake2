// SPDX-License-Identifier: GPL-2.0-or-later
// The lumps and limits of id's qcommon/qfiles.h, and the checks of the CMod_Load functions of qcommon/cmodel.c.

/// One of the nineteen parts of a map file (`LUMP_`), in the order of its header.
///
/// ```swift
/// BSPLump.faces.recordSize  // 20
/// ```
public enum BSPLump: Int, CaseIterable, Sendable {
    /// The text that describes every object in the map.
    case entities

    /// The planes of the tree and of the brushes.
    case planes

    /// The corners of the faces.
    case vertices

    /// What can be seen and heard from where, compressed.
    case visibility

    /// The branches of the tree.
    case nodes

    /// How each texture lies on a surface (`texinfo_t`).
    case textures

    /// The surfaces that are drawn.
    case faces

    /// The colours of the light on the faces.
    case lighting

    /// The leafs of the tree.
    case leafs

    /// The numbers of the faces in each leaf.
    case leafFaces

    /// The numbers of the brushes in each leaf.
    case leafBrushes

    /// The lines between two corners.
    case edges

    /// The numbers of the edges around each face. A negative one is walked backwards.
    case surfaceEdges

    /// The map itself, then its doors, lifts and other parts that move.
    case models

    /// The solid shapes that things collide with.
    case brushes

    /// The sides of the brushes.
    case brushSides

    /// 256 bytes that nothing uses (`LUMP_POP`).
    case pop

    /// The areas that doors divide the map into.
    case areas

    /// The doors between the areas.
    case areaPortals

    /// The size of one record in bytes, which is 1 for text and other plain bytes.
    public var recordSize: Int {
        switch self {
        case .entities, .visibility, .lighting, .pop: 1
        case .leafFaces, .leafBrushes: 2
        case .edges, .surfaceEdges, .brushSides: 4
        case .areas, .areaPortals: 8
        case .vertices, .brushes: 12
        case .planes, .faces: 20
        case .nodes, .leafs: 28
        case .models: 48
        case .textures: 76
        }
    }

    /// The number of records that a map must have, and the most it may have.
    ///
    /// The upper limits are those that id's loaders check, but for the area portals: id's code stopped at 256, the
    /// limit for areas, though it has room for 1,024 (bug B-3.10).
    var allowedCounts: ClosedRange<Int> {
        switch self {
        case .entities: 0...0x4_0000
        case .planes, .nodes, .leafs, .leafBrushes: 1...65_536
        case .visibility: 0...0x10_0000
        case .textures: 1...8192
        case .surfaceEdges: 1...255_999
        case .models: 1...1024
        case .brushes: 0...8192
        case .brushSides: 0...65_536
        case .areas: 0...256
        case .areaPortals: 0...Self.maximumAreaPortalCount
        case .vertices, .faces, .lighting, .leafFaces, .edges, .pop: 0...Int.max
        }
    }

    /// The most doors between areas that a map may have (`MAX_MAP_AREAPORTALS`).
    static let maximumAreaPortalCount = 1024
}
