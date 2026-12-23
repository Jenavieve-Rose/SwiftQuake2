// SPDX-License-Identifier: GPL-2.0-or-later
// What the CMod_Load functions of id's qcommon/cmodel.c and the Mod_Load functions of ref_soft/r_model.c take on trust.
import Quake2Foundation

extension BSPFile {
    /// Checks that everything the records point to is there, so that nothing after this has to.
    ///
    /// - Parameter lumps: The file's lumps, for the places in errors.
    /// - Throws: `MalformedDataError` for the first record that points to something that isn't there.
    func validate(_ lumps: BSPLumpReader) throws(MalformedDataError) {
        try validateDrawing(lumps)
        try validateAnimations(lumps)
        try validateTree(lumps)
        try validateLeafs(lumps)
        try validateBrushes(lumps)
        try validateAreas(lumps)
    }

    /// Checks the faces, their edges and their light.
    ///
    /// - Parameter lumps: The file's lumps.
    /// - Throws: `MalformedDataError` for the first wrong record.
    private func validateDrawing(_ lumps: BSPLumpReader) throws(MalformedDataError) {
        for (index, edge) in edges.enumerated() where max(edge.start, edge.end) >= vertices.count {
            throw lumps.malformed(.edges, index, "there are \(vertices.count) vertices")
        }
        for (index, edge) in surfaceEdges.enumerated() where edge.magnitude >= edges.count {
            throw lumps.malformed(.surfaceEdges, index, "there is no edge \(edge)")
        }
        for (index, face) in faces.enumerated() {
            guard face.plane < planes.count, face.edges.upperBound <= surfaceEdges.count,
                face.texture < textures.count
            else { throw lumps.malformed(.faces, index, "its plane, edges or texture are not there") }
            guard hasRoomForLight(of: face) else {
                throw lumps.malformed(.faces, index, "its light doesn't lie within the \(lighting.count) bytes")
            }
        }
    }

    /// Returns whether the light of a face lies within ``lighting``.
    ///
    /// - Parameter face: A face whose edges and texture have been checked.
    /// - Returns: `true` if it does, or if the face has no light.
    private func hasRoomForLight(of face: BSPFace) -> Bool {
        // A map that was never lit has no lighting at all, and is drawn at full brightness.
        guard let offset = face.lightOffset, !lighting.isEmpty else { return true }
        guard offset <= lighting.count else { return false }
        guard textures[face.texture].flags.isDisjoint(with: [.sky, .warp]) else { return true }
        guard let size = lightmapSize(of: face) else { return false }
        return size.x * size.y * 3 * face.lightCount <= lighting.count - offset
    }

    /// Checks that every animation comes back to its start, which id's renderers waited for without end (bug B-3.8).
    ///
    /// - Parameter lumps: The file's lumps.
    /// - Throws: `MalformedDataError` for the first texture whose animation doesn't.
    private func validateAnimations(_ lumps: BSPLumpReader) throws(MalformedDataError) {
        for (index, texture) in textures.enumerated() {
            var next = texture.next
            var steps = 0
            while let picture = next, picture != index {
                guard picture < textures.count, steps < textures.count else {
                    throw lumps.malformed(.textures, index, "its animation never comes back to it")
                }
                next = textures[picture].next
                steps += 1
            }
            guard texture.next == nil || next != nil else {
                throw lumps.malformed(.textures, index, "its animation ends")
            }
        }
    }

    /// Checks the nodes, the models and the shape of the tree.
    ///
    /// - Parameter lumps: The file's lumps.
    /// - Throws: `MalformedDataError` for the first wrong record.
    private func validateTree(_ lumps: BSPLumpReader) throws(MalformedDataError) {
        for (index, node) in nodes.enumerated() {
            guard planes.indices.contains(node.plane), node.faces.upperBound <= faces.count,
                exists(node.front), exists(node.back)
            else { throw lumps.malformed(.nodes, index, "its plane, faces or children are not there") }
        }
        for (index, model) in models.enumerated() {
            guard model.faces.upperBound <= faces.count, exists(model.root) else {
                throw lumps.malformed(.models, index, "its faces or its tree are not there")
            }
        }
        try validateDepth(lumps)
    }

    /// The most nodes that may lie one below the other.
    ///
    /// The deepest map of the retail game has 80.
    private static let maximumDepth = 1024

    /// Checks that every node has one place in the tree, and that no branch is too long.
    ///
    /// id's code calls itself for every level, so a long branch used up the stack, and a tree whose branches come
    /// together again takes twice as long with every level (bug B-4.2).
    ///
    /// - Parameter lumps: The file's lumps.
    /// - Throws: `MalformedDataError` for the first node that is in the wrong place.
    private func validateDepth(_ lumps: BSPLumpReader) throws(MalformedDataError) {
        var hasParent = Array(repeating: false, count: nodes.count)
        for (index, node) in nodes.enumerated() {
            for case .node(let child) in [node.front, node.back] {
                guard !hasParent[child] else { throw lumps.malformed(.nodes, index, "node \(child) has two parents") }
                hasParent[child] = true
            }
        }
        var waiting = nodes.indices.filter { !hasParent[$0] }.map { (node: $0, depth: 1) }
        var visitedCount = 0
        while let (index, depth) = waiting.popLast() {
            guard depth <= Self.maximumDepth else {
                throw lumps.malformed(.nodes, index, "it is more than \(Self.maximumDepth) levels down")
            }
            visitedCount += 1
            for case .node(let child) in [nodes[index].front, nodes[index].back] { waiting.append((child, depth + 1)) }
        }
        // Nothing above leads to the nodes that are left: they lie on a circle.
        guard visitedCount == nodes.count else {
            throw lumps.malformed(.nodes, 0, "\(nodes.count - visitedCount) nodes are below themselves")
        }
    }

    /// Returns whether a child of a node is there.
    ///
    /// - Parameter child: The child.
    /// - Returns: `true` if there is such a node or leaf.
    private func exists(_ child: BSPNode.Child) -> Bool {
        switch child {
        case .node(let index): index < nodes.count
        case .leaf(let index): index < leafs.count
        }
    }

    /// Checks the leafs and what lies in them.
    ///
    /// - Parameter lumps: The file's lumps.
    /// - Throws: `MalformedDataError` for the first wrong record, or if the first leaf isn't solid or none is empty.
    private func validateLeafs(_ lumps: BSPLumpReader) throws(MalformedDataError) {
        for (index, face) in leafFaces.enumerated() where face >= faces.count {
            throw lumps.malformed(.leafFaces, index, "there is no face \(face)")
        }
        for (index, brush) in leafBrushes.enumerated() where brush >= brushes.count {
            throw lumps.malformed(.leafBrushes, index, "there is no brush \(brush)")
        }
        let clusterCount = visibility?.clusterCount ?? Int.max
        for (index, leaf) in leafs.enumerated() {
            guard leaf.faces.upperBound <= leafFaces.count, leaf.brushes.upperBound <= leafBrushes.count,
                leaf.cluster ?? 0 < max(clusterCount, 1), (0..<max(areas.count, 1)).contains(leaf.area)
            else { throw lumps.malformed(.leafs, index, "its faces, brushes, cluster or area are not there") }
        }
        guard leafs[0].contents == .solid else { throw lumps.malformed(.leafs, 0, "it is not solid") }
        guard leafs.dropFirst().contains(where: { $0.contents == [] }) else {
            throw lumps.malformed(.leafs, 0, "no leaf is empty")
        }
    }

    /// Checks the brushes and their sides.
    ///
    /// - Parameter lumps: The file's lumps.
    /// - Throws: `MalformedDataError` for the first wrong record.
    private func validateBrushes(_ lumps: BSPLumpReader) throws(MalformedDataError) {
        for (index, brush) in brushes.enumerated() where brush.sides.upperBound > brushSides.count {
            throw lumps.malformed(.brushes, index, "there are \(brushSides.count) sides")
        }
        for (index, side) in brushSides.enumerated() {
            guard side.plane < planes.count, side.texture ?? 0 < textures.count else {
                throw lumps.malformed(.brushSides, index, "its plane or texture is not there")
            }
        }
    }

    /// Checks the areas and the doors between them.
    ///
    /// - Parameter lumps: The file's lumps.
    /// - Throws: `MalformedDataError` for the first wrong record.
    private func validateAreas(_ lumps: BSPLumpReader) throws(MalformedDataError) {
        for (index, area) in areas.enumerated() where area.portals.upperBound > areaPortals.count {
            throw lumps.malformed(.areas, index, "there are \(areaPortals.count) area portals")
        }
        for (index, portal) in areaPortals.enumerated() {
            guard (0..<BSPLump.maximumAreaPortalCount).contains(portal.number),
                areas.indices.contains(portal.otherArea)
            else { throw lumps.malformed(.areaPortals, index, "its number or its area is not there") }
        }
    }
}
