// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Collision
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("A room made by hand")
struct RoomTests {
    /// A player's box.
    private static let player = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))

    /// Returns a room with a floor at height 0 whose brush side has no texture.
    ///
    /// - Returns: The map.
    /// - Throws: `MalformedDataError` if the builder is wrong.
    private static func room() throws -> CollisionMap {
        CollisionMap(try BSPFile(BSPBuilder.withSolidFloor.bytes, name: "room.bsp"))
    }

    @Test("T4.1, B-0.8: a fall ends just above a floor that has no texture")
    func fall() throws {
        let map = try Self.room()
        var workspace = TraceWorkspace()
        let query = TraceQuery(from: SIMD3(32, 32, 50), to: SIMD3(32, 32, -10), box: .point, mask: .solidMask)
        let trace = map.trace(query, using: &workspace)
        #expect(trace.fraction == (50 - 0.03125) / 60)
        #expect(trace.end.z == 0.03125)
        #expect(trace.normal == SIMD3(0, 0, 1))
        #expect(trace.contents == .solid)
        #expect(trace.surface == TraceSurface(texture: nil, flags: [], value: 0))
        #expect(!trace.startsSolid && !trace.isAllSolid)
    }

    @Test("T4.1: a box stops with its lowest side above the floor, and is inside it if it starts there")
    func boxes() throws {
        let map = try Self.room()
        var workspace = TraceWorkspace()
        let fall = TraceQuery(from: SIMD3(32, 32, 60), to: SIMD3(32, 32, 0), box: Self.player, mask: .solidMask)
        #expect(map.trace(fall, using: &workspace).end.z == 24.03125)
        let stay = TraceQuery(from: SIMD3(32, 32, 10), to: SIMD3(32, 32, 10), box: Self.player, mask: .solidMask)
        let stuck = map.trace(stay, using: &workspace)
        #expect(stuck.isAllSolid && stuck.startsSolid && stuck.fraction == 0 && stuck.end == stay.start)
        let above = SIMD3<Float>(32, 32, 24)
        let clear = TraceQuery(from: above, to: above, box: Self.player, mask: .solidMask)
        #expect(map.trace(clear, using: &workspace).isAllSolid)
        let water = TraceQuery(from: fall.start, to: fall.end, box: Self.player, mask: .waterMask)
        #expect(map.trace(water, using: &workspace).fraction == 1)
    }

    @Test("T4.1: contents, leafs, clusters and the map without a file")
    func queries() throws {
        let map = try Self.room()
        #expect(map.contents(at: SIMD3(32, 32, 1)) == [])
        #expect(map.contents(at: SIMD3(32, 32, -1)) == .solid)
        #expect(map.leaf(at: SIMD3(32, 32, 0)) == 1)
        #expect(map.leafs[1].cluster == 0 && map.leafs[2].cluster == nil)
        #expect(map.clusterCount == 1)
        #expect(map.models[0].bounds == BoundingBox(from: SIMD3(-1, -1, -1), to: SIMD3(65, 65, 65)))
        #expect(map.clusters(from: 0, by: .sight).contains(0))
        #expect(!map.clusters(from: nil, by: .sight).contains(0))
        let across = BoundingBox(from: SIMD3(0, 0, -8), to: SIMD3(8, 8, 8))
        #expect(map.leafs(touching: across, limit: 8) == TouchedLeafs(leafs: [1, 2], topNode: 0))
        #expect(map.leafs(touching: across, limit: 1) == TouchedLeafs(leafs: [1], topNode: 0))

        var workspace = TraceWorkspace()
        let query = TraceQuery(from: .zero, to: SIMD3(9, 9, 9), box: .point, mask: .everything)
        #expect(CollisionMap.empty.trace(query, using: &workspace).fraction == 1)
        #expect(CollisionMap.empty.contents(at: .zero) == [])
        #expect(CollisionMap.empty.leaf(at: .zero) == 0)
        #expect(CollisionMap.empty.clusters(from: 0, by: .sight).bytes == [255])
    }

    @Test("T4.1: a map whose visibility was never worked out shows everything")
    func noVisibility() throws {
        var builder = BSPBuilder.withSolidFloor
        builder.lumps[3] = []
        let map = CollisionMap(try BSPFile(builder.bytes, name: "room.bsp"))
        #expect(map.clusters(from: 0, by: .hearing).bytes == [255])
        #expect(map.clusters(from: nil, by: .hearing).bytes == [0])
    }

    @Test("T4.1: a monster's box is solid from its smallest corner up to its largest")
    func monsterBox() throws {
        let map = try Self.room()
        let shape = CollisionShape.box(Self.player)
        let placement = Placement(origin: SIMD3(100, 0, 0), angles: SIMD3(0, 45, 0))
        #expect(map.contents(at: SIMD3(84, -16, -24), in: shape, placedAt: placement) == .monster)
        #expect(map.contents(at: SIMD3(116, 0, 0), in: shape, placedAt: placement) == [])
        var workspace = TraceWorkspace()
        let shot = TraceQuery(from: .zero, to: SIMD3(200, 0, 0), box: .point, mask: .shotMask)
        let trace = map.trace(shot, against: shape, placedAt: placement, using: &workspace)
        #expect(trace.end.x == 200 * trace.fraction && trace.fraction == (84 - 0.03125) / 200)
        #expect(trace.normal == SIMD3(-1, 0, 0) && trace.contents == .monster)
    }

    @Test("4.2: at a corner the first side counts, and a way that only grazes an edge is free")
    func corners() {
        let cube = CollisionShape.box(BoundingBox(from: .zero, to: SIMD3(10, 10, 10)))
        var workspace = TraceWorkspace()
        let corner = TraceQuery(from: SIMD3(-8, -8, 5), to: SIMD3(8, 8, 5), box: .point, mask: .shotMask)
        let hit = CollisionMap.empty.trace(corner, against: cube, using: &workspace)
        #expect(hit.normal == SIMD3(-1, 0, 0) && hit.fraction == (8 - 0.03125) / 16)
        let edge = TraceQuery(from: SIMD3(-8, 2, 5), to: SIMD3(8, 18, 5), box: .point, mask: .shotMask)
        #expect(CollisionMap.empty.trace(edge, against: cube, using: &workspace).fraction == 1)
    }

    @Test("B-4.4: a model that is turned two ways gives the direction it was hit from")
    func turnedNormal() throws {
        let map = try Self.room()
        var workspace = TraceWorkspace()
        for angles in [SIMD3<Float>(30, 45, 0), SIMD3(-30, 180, 0), SIMD3(10, 20, 30), SIMD3(0, 90, 0)] {
            // The room's floor, turned: its normal is the direction that was up.
            let up = AngleAxes(angles: angles).up
            let query = TraceQuery(from: up * 20, to: up * -20, box: .point, mask: .solidMask)
            let placement = Placement(origin: .zero, angles: angles)
            let trace = map.trace(query, against: .world, placedAt: placement, using: &workspace)
            #expect(trace.fraction < 1)
            #expect((trace.normal - up).length < 1e-6)
        }
    }

    @Test("4.8, A4.1: traces side by side give the same as one after the other")
    func batches() async throws {
        let map = try Self.room()
        var generator = SeededGenerator(seed: 0x48)
        let queries = (0..<3000).map { _ in
            let start = generator.vector(from: -80, to: 80)
            let end = generator.vector(from: -80, to: 80)
            return TraceQuery(from: start, to: end, box: generator.box(), mask: .solidMask)
        }
        let serial = await map.traces(queries, execution: .serial)
        #expect(await map.traces(queries, execution: .parallel) == serial)
        #expect(serial.count == 3000 && serial.contains { $0.fraction < 1 })
        #expect(await map.traces([], execution: .parallel) == [])
    }
}

extension BSPBuilder {
    /// The builder's room with rock below the floor, as a map compiler makes it: a leaf that holds the brush.
    static var withSolidFloor: BSPBuilder {
        var builder = BSPBuilder()
        var node = ByteBuilder()
        node.append(integers: [0, -2, -3])
        node.append(shorts: [0, 0, 0, 64, 64, 64, 0, 1])
        builder.lumps[4] = node.bytes
        var leaf = ByteBuilder()
        leaf.append(Int32(1))
        leaf.append(shorts: [-1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1])
        builder.lumps[8] += leaf.bytes
        return builder
    }
}
