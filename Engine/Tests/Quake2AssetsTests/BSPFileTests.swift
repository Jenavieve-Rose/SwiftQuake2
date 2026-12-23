// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Maps")
struct BSPFileTests {
    /// Reads the map that a builder gives.
    ///
    /// - Parameter builder: The builder.
    /// - Returns: The map.
    /// - Throws: The reader's error.
    private func map(_ builder: BSPBuilder) throws(MalformedDataError) -> BSPFile {
        try BSPFile(builder.bytes, name: "maps/test.bsp")
    }

    @Test("3.1: the smallest map comes back field by field")
    func smallestMap() throws {
        let builder = BSPBuilder()
        let map = try map(builder)
        #expect(map.planes == [Plane(normal: SIMD3(0, 0, 1), distance: 0, kind: .z)])
        #expect(map.nodes[0].front == .leaf(1) && map.nodes[0].back == .leaf(0))
        #expect(map.leafs[0].contents == .solid && map.leafs[0].cluster == nil)
        #expect(map.leafs[1].cluster == 0 && map.leafs[1].brushes == 0..<1)
        #expect(map.textures[0].name == "test/floor" && map.textures[0].next == nil)
        #expect(map.brushSides[0].plane == 0 && map.brushSides[0].texture == nil)
        #expect(map.areas[1].portals == 1..<2 && map.areaPortals[1].otherArea == 0)
        #expect(map.faces[0].lightCount == 1)
        #expect(map.corners(of: map.faces[0]) == [[0, 0, 0], [0, 64, 0], [64, 64, 0], [64, 0, 0]])
        #expect(map.lightmapSize(of: map.faces[0]) == SIMD2(5, 5))
        for lump in BSPLump.allCases {
            guard let bytes = map.encoded(lump) else { continue }
            #expect(bytes == builder.lumps[lump.rawValue], "\(lump)")
        }
    }

    @Test("3.1: the text of the objects")
    func entities() throws {
        var builder = BSPBuilder()
        let entities = try map(builder).entities()
        #expect(entities.count == 2)
        #expect(entities[0]["SKY"] == "unit1_" && entities[0]["message"] == nil)
        #expect(entities[1].pairs.map { [$0.key, $0.value] } == [["classname", "light"]])
        for text in ["{ \"classname\" }", "{ \"classname\" \"light\"", "\"light\" }"] {
            builder.lumps[0] = Array(text.utf8)
            #expect(throws: MalformedDataError.self) { try map(builder).entities() }
        }
    }

    @Test("3.1: what can be seen from where, with a run of zeros that goes on past the row")
    func visibility() throws {
        var builder = BSPBuilder()
        var lump = ByteBuilder()
        // Nine clusters see through rows of two bytes: a plain one, and one of zeros.
        lump.append(Int32(9))
        for cluster in 0..<9 { lump.append(integers: cluster == 4 ? [76, 78] : [78, 78]) }
        lump.append(bytes: [0b0010_0001, 1, 0, 200])
        builder.lumps[3] = lump.bytes
        let visibility = try #require(try map(builder).visibility)
        #expect(visibility.row(for: 4, by: .sight) == [0b0010_0001, 1])
        #expect(visibility.row(for: 4, by: .hearing) == [0, 0])
        #expect([0, 5, 8].allSatisfy { visibility.isVisible(cluster: $0, from: 4, by: .sight) })
        #expect(!visibility.isVisible(cluster: 1, from: 4, by: .sight))
        builder.lumps[3] = []
        #expect(try map(builder).visibility == nil)
        builder.lumps[3] = Array(lump.bytes.dropLast())
        #expect(throws: MalformedDataError.self) { try map(builder) }
    }

    @Test("B-3.9: numbers of 16 bits count to 65,535")
    func bigNumbers() throws {
        var builder = BSPBuilder()
        for lump in [1, 6] { builder.lumps[lump] = Array(repeatElement(builder.lumps[lump], count: 40_000).joined()) }
        builder.put(UInt16(39_999), in: 6, at: 39_999 * 20)
        builder.put(UInt16(39_999), in: 9, at: 0)
        builder.put(UInt16(39_999), in: 4, at: 24)
        let map = try map(builder)
        #expect(map.leafFaces == [39_999])
        #expect(map.faces[39_999].plane == 39_999)
        #expect(map.nodes[0].faces == 39_999..<40_000)
    }

    @Test("B-3.10: a map can have 1,024 area portals, four times as many as areas", arguments: [1024, 1025])
    func manyAreaPortals(count: Int) throws {
        var builder = BSPBuilder()
        builder.lumps[18] = Array(repeatElement(builder.lumps[18].prefix(8), count: count).joined())
        if count <= 1024 {
            #expect(try map(builder).areaPortals.count == count)
        } else {
            #expect(throws: MalformedDataError.self) { try map(builder) }
        }
    }

    @Test("B-3.11, B-3.8: an animation goes round, through the first texture too, or the map is refused")
    func animations() throws {
        var builder = BSPBuilder()
        builder.lumps[5] = Array(repeatElement(builder.lumps[5], count: 4).joined())
        for (index, next) in [1, 2, 0, -1].enumerated() { builder.put(Int32(next), in: 5, at: index * 76 + 72) }
        let map = try map(builder)
        #expect(map.animation(from: 0) == [0, 1, 2])
        #expect(map.animation(from: 2) == [2, 0, 1])
        #expect(map.animation(from: 3) == [3])
        // The fourth leads into the circle but isn't a part of it; the second leads to one that is still.
        builder.put(Int32(1), in: 5, at: 3 * 76 + 72)
        #expect(throws: MalformedDataError.self) { try self.map(builder) }
        builder.put(Int32(-1), in: 5, at: 3 * 76 + 72)
        builder.put(Int32(3), in: 5, at: 76 + 72)
        #expect(throws: MalformedDataError.self) { try self.map(builder) }
    }

    /// A number in a map that is changed to a wrong one.
    struct Damage: Sendable, CustomTestStringConvertible {
        /// The lump that is changed.
        let lump: BSPLump

        /// The place in the lump, in bytes.
        let offset: Int

        /// The wrong number.
        let value: Int32

        /// A Boolean value that indicates whether the number has 16 bits and not 32.
        var isShort = true

        /// What the wrong number is, for the test's name.
        let testDescription: String
    }

    @Test(
        "3.1, B-3.6: a number that points nowhere is found, and the error names the lump",
        arguments: [
            Damage(lump: .planes, offset: 16, value: 6, isShort: false, testDescription: "a plane's type"),
            Damage(lump: .nodes, offset: 0, value: 1, isShort: false, testDescription: "a node's plane"),
            Damage(lump: .nodes, offset: 0, value: -1, isShort: false, testDescription: "a negative plane"),
            Damage(lump: .nodes, offset: 4, value: 1, isShort: false, testDescription: "a node's child node"),
            Damage(lump: .nodes, offset: 4, value: 0, isShort: false, testDescription: "a node below itself"),
            Damage(lump: .nodes, offset: 8, value: -3, isShort: false, testDescription: "a node's child leaf"),
            Damage(lump: .nodes, offset: 26, value: 2, testDescription: "a node's faces"),
            Damage(lump: .textures, offset: 72, value: 1, isShort: false, testDescription: "a next texture"),
            Damage(lump: .faces, offset: 0, value: 1, testDescription: "a face's plane"),
            Damage(lump: .faces, offset: 4, value: -1, isShort: false, testDescription: "a negative first edge"),
            Damage(lump: .faces, offset: 8, value: 5, testDescription: "a face's edges"),
            Damage(lump: .faces, offset: 10, value: 1, testDescription: "a face's texture"),
            Damage(lump: .faces, offset: 16, value: -2, isShort: false, testDescription: "a negative light"),
            Damage(lump: .faces, offset: 16, value: 1, isShort: false, testDescription: "a light past the end"),
            Damage(lump: .faces, offset: 13, value: 0, testDescription: "more lights than there are"),
            Damage(lump: .leafs, offset: 0, value: 0, isShort: false, testDescription: "a first leaf of air"),
            Damage(lump: .leafs, offset: 28, value: 1, isShort: false, testDescription: "no leaf of air"),
            Damage(lump: .leafs, offset: 32, value: 1, testDescription: "a leaf's cluster"),
            Damage(lump: .leafs, offset: 32, value: -2, testDescription: "a negative cluster"),
            Damage(lump: .leafs, offset: 34, value: 2, testDescription: "a leaf's area"),
            Damage(lump: .leafs, offset: 34, value: -1, testDescription: "a negative area"),
            Damage(lump: .leafs, offset: 48, value: 1, testDescription: "a leaf's faces"),
            Damage(lump: .leafs, offset: 54, value: 2, testDescription: "a leaf's brushes"),
            Damage(lump: .leafFaces, offset: 0, value: 1, testDescription: "a leaf face"),
            Damage(lump: .leafBrushes, offset: 0, value: 1, testDescription: "a leaf brush"),
            Damage(lump: .edges, offset: 2, value: 4, testDescription: "an edge's end"),
            Damage(lump: .surfaceEdges, offset: 0, value: 5, isShort: false, testDescription: "an edge"),
            Damage(lump: .surfaceEdges, offset: 0, value: .min, isShort: false, testDescription: "the lowest edge"),
            Damage(lump: .models, offset: 36, value: 1, isShort: false, testDescription: "a model's node"),
            Damage(lump: .models, offset: 44, value: 2, isShort: false, testDescription: "a model's faces"),
            Damage(lump: .models, offset: 44, value: -1, isShort: false, testDescription: "a negative face count"),
            Damage(lump: .brushes, offset: 4, value: 2, isShort: false, testDescription: "a brush's sides"),
            Damage(lump: .brushSides, offset: 0, value: 1, testDescription: "a side's plane"),
            Damage(lump: .brushSides, offset: 2, value: 1, testDescription: "a side's texture"),
            Damage(lump: .brushSides, offset: 2, value: -2, testDescription: "a side's negative texture"),
            Damage(lump: .areas, offset: 0, value: 3, isShort: false, testDescription: "an area's portals"),
            Damage(lump: .areaPortals, offset: 0, value: 1024, isShort: false, testDescription: "a portal's number"),
            Damage(lump: .areaPortals, offset: 4, value: 2, isShort: false, testDescription: "a portal's area"),
            Damage(lump: .visibility, offset: 0, value: 2, isShort: false, testDescription: "too many clusters"),
            Damage(lump: .visibility, offset: 4, value: 13, isShort: false, testDescription: "a row past the end"),
            Damage(lump: .visibility, offset: 8, value: -1, isShort: false, testDescription: "a negative row"),
        ])
    func wrongNumber(_ damage: Damage) {
        var builder = BSPBuilder()
        if damage.isShort {
            builder.put(Int16(damage.value), in: damage.lump.rawValue, at: damage.offset)
        } else {
            builder.put(damage.value, in: damage.lump.rawValue, at: damage.offset)
        }
        let error = #expect(throws: MalformedDataError.self) { try map(builder) }
        #expect(error?.section == "\(damage.lump)")
    }

    @Test("3.1: a wrong header, or a lump of the wrong size", arguments: BSPLump.allCases)
    func wrongLump(_ lump: BSPLump) {
        for place in [(Int32.max, Int32(4)), (-4, 4), (0, -lumpSize(lump)), (0, .max)] {
            var builder = BSPBuilder()
            builder.places[lump.rawValue] = (offset: place.0, length: place.1)
            let error = #expect(throws: MalformedDataError.self) { try map(builder) }
            #expect(error?.section == "\(lump)")
        }
        guard lump.recordSize > 1 else { return }
        var builder = BSPBuilder()
        builder.lumps[lump.rawValue].removeLast()
        #expect(throws: MalformedDataError.self) { try map(builder) }
    }

    /// Returns the size of a lump's record as the header's type.
    ///
    /// - Parameter lump: The lump.
    /// - Returns: The size.
    private func lumpSize(_ lump: BSPLump) -> Int32 {
        Int32(lump.recordSize)
    }

    @Test("3.1: another kind of file, another version and an empty file")
    func wrongHeader() {
        var builder = BSPBuilder()
        builder.magic = "VBSP"
        #expect(throws: MalformedDataError.self) { try map(builder) }
        builder.magic = "IBSP"
        builder.version = 46
        #expect(throws: MalformedDataError.self) { try map(builder) }
        #expect(throws: MalformedDataError.self) { try BSPFile([], name: "empty.bsp") }
        #expect(throws: MalformedDataError.self) { try BSPFile(Array("IBSP".utf8), name: "short.bsp") }
    }

    @Test("3.1: a lit face so far out that its light has no size")
    func farFace() {
        var builder = BSPBuilder()
        for value in [Float.infinity, .nan, 1e30] {
            builder.put(value.bitPattern, in: 5, at: 12)
            #expect(throws: MalformedDataError.self) { try map(builder) }
        }
        // Without any lighting the map is drawn at full brightness, so nothing asks for the size.
        builder.lumps[7] = []
        #expect(throws: Never.self) { try map(builder) }
    }
}
