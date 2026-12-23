// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Foundation
import Quake2TestSupport

extension BSPFile {
    /// Writes the records back as they stand in a file, to compare them with the file that they came from.
    ///
    /// - Parameter lump: The lump.
    /// - Returns: The lump's bytes, or `nil` for a lump that isn't kept field by field.
    func encoded(_ lump: BSPLump) -> [UInt8]? {
        var file = ByteBuilder()
        switch lump {
        case .entities, .visibility, .pop: return nil
        case .planes: for plane in planes { file.append(plane) }
        case .vertices: for vertex in vertices { file.append(vertex) }
        case .nodes: for node in nodes { file.append(node) }
        case .textures: for texture in textures { file.append(texture) }
        case .faces: for face in faces { file.append(face) }
        case .lighting: return lighting
        case .leafs: for leaf in leafs { file.append(leaf) }
        case .leafFaces: for face in leafFaces { file.append(face) }
        case .leafBrushes: for brush in leafBrushes { file.append(brush) }
        case .edges: for edge in edges { file.append(range: [edge.start, edge.end], as: UInt16.self) }
        case .surfaceEdges: file.append(integers: surfaceEdges)
        case .models: for model in models { file.append(model) }
        case .brushes:
            for brush in brushes {
                file.append(range: [brush.sides.lowerBound, brush.sides.count], as: Int32.self)
                file.append(brush.contents.rawValue)
            }
        case .brushSides:
            for side in brushSides { file.append(range: [side.plane, side.texture ?? -1], as: UInt16.self) }
        case .areas:
            for area in areas { file.append(range: [area.portals.count, area.portals.lowerBound], as: Int32.self) }
        case .areaPortals:
            for portal in areaPortals { file.append(range: [portal.number, portal.otherArea], as: Int32.self) }
        }
        return file.bytes
    }
}

extension ByteBuilder {
    /// Appends integers as another type, keeping their lowest bits.
    ///
    /// - Parameters:
    ///   - numbers: The integers.
    ///   - type: The type that the file has.
    fileprivate mutating func append<Value: FixedWidthInteger>(range numbers: [Int], as type: Value.Type) {
        for number in numbers { append(Value(truncatingIfNeeded: number)) }
    }

    /// Appends a point or a direction.
    ///
    /// - Parameter vector: The vector.
    fileprivate mutating func append(_ vector: SIMD3<Float>) {
        append(floats: [vector.x, vector.y, vector.z])
    }

    /// Appends the corners of a box.
    ///
    /// - Parameters:
    ///   - minimum: The smallest coordinates.
    ///   - maximum: The largest coordinates.
    fileprivate mutating func append(boxFrom minimum: SIMD3<Int16>, to maximum: SIMD3<Int16>) {
        append(shorts: [minimum.x, minimum.y, minimum.z, maximum.x, maximum.y, maximum.z])
    }

    /// Appends the number of a node or a leaf.
    ///
    /// - Parameter child: The node or leaf.
    fileprivate mutating func append(_ child: BSPNode.Child) {
        switch child {
        case .node(let index): append(Int32(index))
        case .leaf(let index): append(Int32(-1 - index))
        }
    }

    /// Appends a plane.
    ///
    /// - Parameter plane: The plane.
    fileprivate mutating func append(_ plane: Plane) {
        append(plane.normal)
        append(plane.distance)
        append(Int32(plane.kind.rawValue))
    }

    /// Appends a node.
    ///
    /// - Parameter node: The node.
    fileprivate mutating func append(_ node: BSPNode) {
        append(Int32(node.plane))
        append(node.front)
        append(node.back)
        append(boxFrom: node.minimum, to: node.maximum)
        append(range: [node.faces.lowerBound, node.faces.count], as: UInt16.self)
    }

    /// Appends a texture's place.
    ///
    /// The name is cut from its field, whose other bytes id's tools leave as zeros.
    ///
    /// - Parameter texture: The texture's place.
    fileprivate mutating func append(_ texture: BSPTexture) {
        for row in [texture.horizontal, texture.vertical] { append(floats: row.indices.map { row[$0] }) }
        append(integers: [texture.flags.rawValue, Int32(texture.value)])
        append(text: texture.name, paddedTo: 32)
        append(Int32(texture.next ?? -1))
    }

    /// Appends a face.
    ///
    /// - Parameter face: The face.
    fileprivate mutating func append(_ face: BSPFace) {
        append(range: [face.plane, face.isOnBack ? 1 : 0], as: UInt16.self)
        append(Int32(face.edges.lowerBound))
        append(range: [face.edges.count, face.texture], as: UInt16.self)
        append(bytes: face.styles.indices.map { face.styles[$0] })
        append(Int32(face.lightOffset ?? -1))
    }

    /// Appends a leaf.
    ///
    /// - Parameter leaf: The leaf.
    fileprivate mutating func append(_ leaf: BSPLeaf) {
        append(leaf.contents.rawValue)
        append(range: [leaf.cluster ?? -1, leaf.area], as: Int16.self)
        append(boxFrom: leaf.minimum, to: leaf.maximum)
        append(range: [leaf.faces.lowerBound, leaf.faces.count], as: UInt16.self)
        append(range: [leaf.brushes.lowerBound, leaf.brushes.count], as: UInt16.self)
    }

    /// Appends a model.
    ///
    /// - Parameter model: The model.
    fileprivate mutating func append(_ model: BSPModel) {
        append(model.minimum)
        append(model.maximum)
        append(model.origin)
        append(model.root)
        append(range: [model.faces.lowerBound, model.faces.count], as: Int32.self)
    }
}
