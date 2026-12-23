// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Collision
@testable import Quake2Server

@Suite("The world and its entities")
struct WorldTests {
    /// A room of 64 units with nothing in it.
    private var world: ServerWorld

    /// Builds the room.
    ///
    /// - Throws: An error if the map can't be read.
    init() throws {
        world = ServerWorld(map: CollisionMap(try BSPFile(BSPBuilder().bytes, name: "room")))
    }

    /// Links a box of 16 units.
    ///
    /// - Parameters:
    ///   - index: Its place in the list.
    ///   - origin: Where its middle is.
    ///   - solidity: What it does to things that move into it.
    /// - Returns: The entity.
    /// - Throws: An error if there is no such place.
    private mutating func addBox(
        _ index: Int, at origin: SIMD3<Float>, solidity: Solidity = .box
    ) throws -> EntityNumber {
        let number = try #require(EntityNumber(index))
        world[number].isInUse = true
        world[number].solidity = solidity
        world[number].box = BoundingBox(from: SIMD3(-8, -8, -8), to: SIMD3(8, 8, 8))
        world[number].state.origin = origin
        world.link(number)
        return number
    }

    /// Returns what a point meets on its way along the x axis.
    ///
    /// - Parameters:
    ///   - passed: The entity that moves, or `nil`.
    ///   - mask: What stops it.
    /// - Returns: The entity that was hit, or the map.
    private mutating func firstHit(
        passing passed: EntityNumber? = nil, mask: Contents = .monsterSolidMask
    ) -> EntityNumber? {
        let query = TraceQuery(from: SIMD3(2, 32, 32), to: SIMD3(62, 32, 32), box: .point, mask: mask)
        return world.trace(query, passing: passed).entity
    }

    @Test("The world knows which entities are linked")
    mutating func linkState() throws {
        let number = try addBox(5, at: SIMD3(20, 32, 32))
        #expect(world.isLinked(number))
        world.unlink(number)
        #expect(!world.isLinked(number))
    }

    @Test("Only linked entities are found, each until it is unlinked")
    mutating func linking() throws {
        let everywhere = BoundingBox(from: SIMD3(0, 0, 0), to: SIMD3(64, 64, 64))
        let first = try addBox(5, at: SIMD3(20, 32, 32))
        let second = try addBox(3, at: SIMD3(44, 32, 32))
        let trigger = try addBox(4, at: SIMD3(32, 32, 32), solidity: .trigger)
        #expect(world.entities(in: everywhere, of: .solid) == [first, second])
        #expect(world.entities(in: everywhere, of: .trigger) == [trigger])
        world.link(first)
        #expect(world.entities(in: everywhere, of: .solid) == [second, first], "a new link goes to the end")
        world.unlink(second)
        world.unlink(second)
        #expect(world.entities(in: everywhere, of: .solid) == [first])
        world[first].isInUse = false
        world.link(first)
        #expect(world.entities(in: everywhere, of: .solid).isEmpty)
    }

    @Test("A full list says so")
    mutating func limit() throws {
        let first = try addBox(1, at: SIMD3(20, 32, 32))
        _ = try addBox(2, at: SIMD3(44, 32, 32))
        let box = BoundingBox(from: SIMD3(0, 0, 0), to: SIMD3(64, 64, 64))
        #expect(world.entities(in: box, of: .solid, limit: 1) == [first])
        #expect(world.takeOutput() == "SV_AreaEdicts: MAXCOUNT\n")
        #expect(world.takeOutput().isEmpty)
    }

    @Test("A move passes through its own entity, its owner and what it owns")
    mutating func owners() throws {
        let near = try addBox(1, at: SIMD3(20, 32, 32))
        let far = try addBox(2, at: SIMD3(44, 32, 32))
        #expect(firstHit() == near)
        #expect(firstHit(passing: near) == far)
        world[near].owner = world.reference(to: far)
        #expect(firstHit(passing: far) == .world, "it owns the other")
        #expect(firstHit(passing: near) == .world, "the other owns it")
        world[far].generation += 1
        #expect(firstHit(passing: far) == near, "a new entity in the owner's place isn't the owner")
        #expect(world.entity(world[near].owner) == nil)
    }

    @Test("Dead monsters stop only the moves that look for them")
    mutating func deadMonsters() throws {
        let corpse = try addBox(1, at: SIMD3(20, 32, 32))
        world[corpse].flags = .deadMonster
        world.link(corpse)
        #expect(firstHit() == .world)
        #expect(firstHit(mask: .shotMask) == corpse)
        #expect(world[corpse].state.solid == 0, "players don't expect to be stopped by it")
    }

    @Test("The box is sent in steps of 8 units")
    mutating func packedBox() throws {
        let entity = try addBox(1, at: SIMD3(32, 32, 32))
        #expect(world[entity].state.solid == 5 << 10 | 1 << 5 | 1)
        world[entity].box = BoundingBox(from: SIMD3(-900, -900, -900), to: SIMD3(900, 900, 900))
        world.link(entity)
        #expect(world[entity].state.solid == 63 << 10 | 31 << 5 | 31)
    }

    @Test("An entity across three areas is reported to developers while the map loads")
    mutating func areas() throws {
        var entity = SharedEntity(number: .world)
        let leafs = [1, 1, 2, 3, 2].map { CollisionMap.Leaf(contents: [], cluster: nil, area: $0) }
        #expect(entity.updateVisibility(leafs, topNode: nil, isCut: false) == 2)
        #expect(entity.area == 1 && entity.secondArea == 2)
        #expect(entity.clusterCount == 0)
    }

    @Test("B-6.9: a moving entity without a brush model ends the level, not the program")
    mutating func missingBrushModel() throws {
        let door = try addBox(1, at: SIMD3(20, 32, 32), solidity: .brushModel)
        world[door].state.model = ModelIndex(rawValue: 9)
        #expect(firstHit() == .world)
        #expect(world.failure == .drop("MOVETYPE_PUSH with a non bsp model"))
    }
}
