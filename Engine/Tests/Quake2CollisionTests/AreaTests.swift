// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Collision
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Areas and hostile maps")
struct AreaTests {
    /// Returns the connections of a map with some areas.
    ///
    /// - Parameters:
    ///   - areas: The number of doors in each area, and the position of its first one.
    ///   - portals: The number of each door, and the area behind it.
    /// - Returns: The connections, with every door closed.
    /// - Throws: `MalformedDataError` if the map is refused.
    private static func connections(areas: [Int32], portals: [Int32]) throws -> AreaConnections {
        var builder = BSPBuilder()
        var lump = ByteBuilder()
        lump.append(integers: areas)
        builder.lumps[17] = lump.bytes
        lump = ByteBuilder()
        lump.append(integers: portals)
        builder.lumps[18] = lump.bytes
        return AreaConnections(CollisionMap(try BSPFile(builder.bytes, name: "areas.bsp")))
    }

    /// Opens or closes a door, outside of the macros, which can't change anything.
    ///
    /// - Parameters:
    ///   - areas: The areas.
    ///   - number: The door's number.
    ///   - isOpen: Whether it is to be open.
    /// - Returns: Whether there can be such a door.
    private static func set(_ areas: inout AreaConnections, _ number: Int, isOpen: Bool) -> Bool {
        areas.setPortal(number, isOpen: isOpen)
    }

    @Test("T4.1: a door connects two areas while it is open")
    func door() throws {
        var areas = try Self.connections(areas: [0, 0, 1, 0, 1, 1], portals: [1, 2, 1, 1])
        #expect(!areas.areConnected(1, 2))
        #expect(areas.bits(from: 1) == [0b010])
        #expect(areas.bits(from: 0) == [0b111])
        try #require(Self.set(&areas, 1, isOpen: true))
        #expect(areas.areConnected(1, 2))
        #expect(areas.bits(from: 2) == [0b110])
        areas.showsEverything = true
        try #require(Self.set(&areas, 1, isOpen: false))
        #expect(areas.areConnected(1, 2) && areas.bits(from: 1) == [255])
    }

    @Test("B-4.1: a door that doesn't exist is ignored")
    func wrongNumber() throws {
        var areas = try Self.connections(areas: [0, 0, 1, 0, 1, 1], portals: [1, 2, 1, 1])
        let before = areas
        for number in [-1000, -1, 3, 1024, Int.max, Int.min] {
            try #require(!Self.set(&areas, number, isOpen: true))
        }
        #expect(areas == before)
        #expect(!areas.areConnected(1, 3) && !areas.areConnected(-1, 1))
        #expect(areas.bits(from: 99) == [0])
    }

    @Test("B-4.3: a door that only one side knows of connects nothing, and play goes on")
    func oneSided() throws {
        var areas = try Self.connections(areas: [0, 0, 0, 0, 1, 0], portals: [1, 1])
        try #require(Self.set(&areas, 1, isOpen: true))
        #expect(!areas.areConnected(1, 2))
        #expect(areas.areConnected(1, 1) && areas.areConnected(2, 2))
    }

    @Test("Doors are saved as id's 1,024 integers, and a state of another size is refused")
    func saving() throws {
        var areas = try Self.connections(areas: [0, 0, 1, 0, 1, 1], portals: [1, 2, 1, 1])
        try #require(Self.set(&areas, 1, isOpen: true))
        let state = areas.savedState
        #expect(state.count == 4096 && state[4] == 1 && state.reduce(0) { $0 + Int($1) } == 1)
        try #require(Self.set(&areas, 1, isOpen: false))
        #expect(throws: MalformedDataError.self) { try areas.restore(from: Array(state.dropLast()), name: "a.sav") }
        #expect(!areas.areConnected(1, 2))
        try areas.restore(from: state, name: "a.sav")
        #expect(areas.areConnected(1, 2))
    }

    /// Returns a map whose tree is a chain.
    ///
    /// - Parameters:
    ///   - depth: The number of nodes, each below the one before.
    ///   - isDoubled: Whether both children of a node are the next one.
    /// - Returns: The file.
    private static func chain(depth: Int32, isDoubled: Bool = false) -> [UInt8] {
        var builder = BSPBuilder.withSolidFloor
        var nodes = ByteBuilder()
        for index in 0..<depth {
            let next = index + 1 < depth ? index + 1 : -3
            nodes.append(integers: [0, isDoubled ? next : -2, next])
            nodes.append(shorts: [0, 0, 0, 64, 64, 64, 0, 0])
        }
        builder.lumps[4] = nodes.bytes
        return builder.bytes
    }

    @Test("B-4.2: a tree deeper than 1,024 levels, or one that comes together again, is refused")
    func deepTree() throws {
        let map = CollisionMap(try BSPFile(Self.chain(depth: 1024), name: "deep.bsp"))
        var workspace = TraceWorkspace()
        let query = TraceQuery(from: SIMD3(0, 0, 9), to: SIMD3(0, 0, -9), box: .point, mask: .solidMask)
        #expect(map.trace(query, using: &workspace).fraction < 1)
        let everything = BoundingBox(from: SIMD3(-9, -9, -9), to: SIMD3(9, 9, 9))
        #expect(map.leafs(touching: everything, limit: 2000).leafs.count == 1025)
        #expect(throws: MalformedDataError.self) { try BSPFile(Self.chain(depth: 1025), name: "deep.bsp") }
        #expect(throws: MalformedDataError.self) { try BSPFile(Self.chain(depth: 60_000), name: "deep.bsp") }
        #expect(throws: MalformedDataError.self) {
            try BSPFile(Self.chain(depth: 40, isDoubled: true), name: "doubled.bsp")
        }
    }
}
