// SPDX-License-Identifier: GPL-2.0-or-later
// CM_LoadMap and the functions that answer questions about a map, of id's qcommon/cmodel.c.
public import Quake2Assets
public import Quake2Foundation

/// A map as things collide with it, see each other and hear each other in it (`cmodel.c`).
///
/// It never changes, so any number of threads can ask it at once; each brings a ``TraceWorkspace``. Which doors are
/// open is kept in ``AreaConnections``.
///
/// ```swift
/// let map = CollisionMap(try BSPFile(bytes, name: "maps/base1.bsp"))
/// var workspace = TraceWorkspace()
/// let step = TraceQuery(from: origin, to: origin - SIMD3(0, 0, 18), box: player, mask: .playerSolidMask)
/// let landing = map.trace(step, using: &workspace)
/// ```
public struct CollisionMap: Sendable {
    /// The map itself, or a part of it that moves by itself (`cmodel_t`).
    public struct Model: Sendable, Hashable {
        /// The box around the model, a unit larger on every side.
        public let bounds: BoundingBox

        /// The point that the model turns around, for sounds and lights.
        public let origin: SIMD3<Float>

        /// The top of the model's tree: a node, or a leaf counted down from -1 (`headnode`).
        let root: Int
    }

    /// A leaf of the map (`cleaf_t`).
    public struct Leaf: Sendable, Hashable {
        /// What fills the leaf.
        public let contents: Contents

        /// The group of leafs that see the same, or `nil` for a leaf that nothing sees from.
        public let cluster: Int?

        /// The area that the leaf lies in.
        public let area: Int
    }

    /// How much larger than in the file a model's box is made on every side (`CMod_LoadSubmodels`).
    private static let modelMargin: Float = 1

    /// The checksum by which a server and a player find out that they have the same map.
    public let checksum: UInt32

    /// The number of clusters.
    public let clusterCount: Int

    /// The map itself, then its doors, lifts and other parts that move.
    public let models: [Model]

    /// The leafs.
    public let leafs: [Leaf]

    /// What can be seen and heard from where, if that was worked out.
    private let visibility: BSPVisibility?

    /// For each part of the map that doors can cut off, the positions of its doors in ``areaPortals``.
    let areas: [Range<Int>]

    /// The doors between the areas.
    let areaPortals: [BSPAreaPortal]

    /// The names of the textures, in the order of the map's list.
    private let textureNames: [String]

    /// The tree of all models.
    let tree: CollisionTree

    /// What there is while no map is loaded: nothing to collide with, in one cluster and one area.
    public static let empty = CollisionMap()

    /// Creates the collision data of a map (`CM_LoadMap`).
    ///
    /// - Parameter file: The map, whose numbers have all been checked.
    public init(_ file: BSPFile) {
        checksum = file.checksum
        clusterCount = (file.leafs.lazy.compactMap(\.cluster).max() ?? -1) + 1
        models = file.models.map { model in
            let root =
                switch model.root {
                case .node(let index): index
                case .leaf(let index): -1 - index
                }
            // One unit larger than in the file, so that something that only touches it is found too.
            let bounds = BoundingBox(from: model.minimum - Self.modelMargin, to: model.maximum + Self.modelMargin)
            return Model(bounds: bounds, origin: model.origin, root: root)
        }
        leafs = file.leafs.map { Leaf(contents: $0.contents, cluster: $0.cluster, area: $0.area) }
        visibility = file.visibility
        areas = file.areas.map(\.portals)
        areaPortals = file.areaPortals
        tree = CollisionTree(file)
        textureNames = file.textures.map(\.name)
    }

    /// Creates the map that is there while none is loaded.
    private init() {
        checksum = 0
        clusterCount = 1
        models = [Model(bounds: .point, origin: .zero, root: 0)]
        leafs = [Leaf(contents: [], cluster: 0, area: 0)]
        visibility = nil
        areas = [0..<0]
        areaPortals = []
        tree = CollisionTree(leafs: [CollisionTree.Leaf(contents: [], brushes: 0..<0)])
        textureNames = []
    }

    /// Returns the name of a surface's texture.
    ///
    /// - Parameter surface: The surface, from a trace against this map.
    /// - Returns: The name, or an empty string for a surface without a texture.
    public func textureName(of surface: TraceSurface) -> String {
        guard let index = surface.texture, textureNames.indices.contains(index) else { return "" }
        return textureNames[index]
    }

    // MARK: - Places

    /// Returns the leaf that a point lies in (`CM_PointLeafnum`).
    ///
    /// - Parameter point: The point.
    /// - Returns: The position in ``leafs``.
    public func leaf(at point: SIMD3<Float>) -> Int {
        tree.nodes.isEmpty ? 0 : tree.leaf(at: point, below: models[0].root)
    }

    /// Returns what there is at a point (`CM_PointContents`, `CM_TransformedPointContents`).
    ///
    /// - Parameters:
    ///   - point: The point.
    ///   - shape: What to look into: the map itself, one of its models, or a box.
    ///   - placement: Where the shape is, or `nil` for the place that the map gives it.
    /// - Returns: The contents, empty for air.
    public func contents(
        at point: SIMD3<Float>, in shape: CollisionShape = .world, placedAt placement: Placement? = nil
    ) -> Contents {
        switch shape {
        case .box(let box):
            let local = placement?.local(point, axes: nil) ?? point
            let isInside = all(local .>= box.minimum) && all(local .< box.maximum)
            return isInside ? .monster : []
        case .model(let index):
            guard !tree.nodes.isEmpty else { return [] }
            let local = placement?.local(point, axes: placement?.axes) ?? point
            return tree.leafs[tree.leaf(at: local, below: models[index].root)].contents
        }
    }

    /// Returns the leafs that a box touches (`CM_BoxLeafnums`).
    ///
    /// - Parameters:
    ///   - box: The box, at its place in the map.
    ///   - limit: The number of leafs after which the rest is left out.
    /// - Returns: The leafs, front before back, and the node that parts them.
    public func leafs(touching box: BoundingBox, limit: Int) -> TouchedLeafs {
        var touched: [Int] = []
        var topNode: Int?
        var waiting = tree.nodes.isEmpty ? [-1] : [models[0].root]
        while let number = waiting.popLast() {
            guard number >= 0 else {
                if touched.count < limit { touched.append(-1 - number) }
                continue
            }
            let node = tree.nodes[number]
            let side = tree.planes[node.plane].side(ofBoxFrom: box.minimum, to: box.maximum)
            if side != .front { waiting.append(node.back) }
            if side != .back { waiting.append(node.front) }
            if side != .front, side != .back, topNode == nil { topNode = number }
        }
        return TouchedLeafs(leafs: touched, topNode: topNode)
    }

    // MARK: - Sight and hearing

    /// Returns the clusters that can be seen or heard from a cluster (`CM_ClusterPVS`, `CM_ClusterPHS`).
    ///
    /// - Parameters:
    ///   - cluster: The cluster, or `nil` for a place that nothing is seen from.
    ///   - sense: Sight or hearing.
    /// - Returns: The clusters: none from no cluster, and all if the map's visibility was never worked out.
    public func clusters(from cluster: Int?, by sense: BSPVisibility.Sense) -> ClusterSet {
        let size = (clusterCount + 7) / 8
        guard let cluster else { return ClusterSet(bytes: Array(repeating: 0, count: size)) }
        guard let visibility else { return ClusterSet(bytes: Array(repeating: 255, count: size)) }
        return ClusterSet(bytes: Array(visibility.row(for: cluster, by: sense).prefix(size)))
    }

    /// Returns whether a set has the cluster of any leaf below a node (`CM_HeadnodeVisible`).
    ///
    /// - Parameters:
    ///   - node: The node, as ``TouchedLeafs/topNode`` gives it. Below `nil` there is no leaf.
    ///   - clusters: The set.
    /// - Returns: `true` if there is such a leaf.
    public func isAnyLeaf(below node: Int?, in clusters: ClusterSet) -> Bool {
        // A saved game could name a node that the map doesn't have.
        guard let node, node < tree.nodes.count, node >= -leafs.count else { return false }
        var waiting = [node]
        while let number = waiting.popLast() {
            if number >= 0 {
                waiting.append(tree.nodes[number].back)
                waiting.append(tree.nodes[number].front)
            } else if let cluster = leafs[-1 - number].cluster, clusters.contains(cluster) {
                return true
            }
        }
        return false
    }
}

extension Placement {
    /// The directions that the shape faces, or `nil` if it isn't turned.
    var axes: AngleAxes? {
        angles == .zero ? nil : AngleAxes(angles: angles)
    }
}
