// SPDX-License-Identifier: GPL-2.0-or-later
// The steps of the reference's program refworld.
import Quake2Collision
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2Server
import Quake2TestSupport

/// A map with 255 made-up entities, and the seeded steps that change them and ask about them.
///
/// ```swift
/// var crowd = SeededCrowd(map: map, seed: 0x6100)
/// #expect(crowd.run() == expected)
/// ```
struct SeededCrowd {
    /// How many places the steps use, with the map's own.
    private static let count = 256

    /// The world that the steps go through.
    private var world: ServerWorld

    /// The source of the steps.
    private var generator: SeededGenerator

    /// The middle of the crowd.
    private var hub = SIMD3<Float>.zero

    /// What the steps gave.
    private var digest = CaptureDigest()

    /// How many entities the box queries found.
    private var found = 0

    /// How many traces hit an entity.
    private var hits = 0

    /// Prepares a world with nothing in it.
    ///
    /// - Parameters:
    ///   - map: The map.
    ///   - seed: The row's seed.
    init(map: CollisionMap, seed: UInt64) {
        world = ServerWorld(map: map)
        generator = SeededGenerator(seed: seed)
        for model in 1..<map.models.count { world.setBrushModel(ModelIndex(rawValue: UInt8(model + 1)), to: model) }
        world[.world].isInUse = true
        world[.world].solidity = .brushModel
        world[.world].state.model = ModelIndex(rawValue: 1)
    }

    /// Runs the row's steps.
    ///
    /// - Returns: The row's last four columns.
    mutating func run() -> [String] {
        world.link(.world)
        for _ in 0..<64 {
            hub = generator.vector(in: world.map.models[0].bounds)
            if world.map.contents(at: hub) == [] { break }
        }
        for _ in 0..<Self.count { changeEntity() }
        for _ in 0..<500 {
            changeEntity()
            askBox()
            askTrace()
        }
        for index in 0..<Self.count { addEntity(Self.number(index)) }
        let full = world.takeOutput().split(separator: "\n").count
        return [String(found), String(full), String(hits), digest.text]
    }

    /// Returns the number of an entity.
    ///
    /// - Parameter index: The place in the list, below 256.
    /// - Returns: The number.
    private static func number(_ index: Int) -> EntityNumber {
        EntityNumber(index) ?? .world
    }

    /// Returns a point near the middle of the crowd.
    ///
    /// - Parameter reach: The most units away on each axis.
    /// - Returns: The point.
    private mutating func place(within reach: Float) -> SIMD3<Float> {
        generator.vector(from: -reach, to: reach) + hub
    }

    // MARK: Entities

    /// Makes an entity a mover: one of the map's own models.
    ///
    /// - Parameter entity: The entity.
    private mutating func makeMover(_ entity: EntityNumber) {
        let model = 1 + generator.number(below: world.map.models.count - 1)
        let box = world.map.models[model].bounds
        world[entity].solidity = .brushModel
        world[entity].state.model = ModelIndex(rawValue: UInt8(model + 1))
        world[entity].box = box
        world[entity].state.origin = place(within: 300) - (box.minimum + box.maximum) * 0.5
        world[entity].state.angles = .zero
        switch generator.number(below: 4) {
        case 0: world[entity].state.angles = generator.vector(from: -360, to: 360)
        case 1: world[entity].state.angles.y = Float(90 * generator.number(below: 4))
        default: break
        }
    }

    /// Makes an entity a box, a trigger or something that nothing touches.
    ///
    /// - Parameter entity: The entity.
    private mutating func makeBox(_ entity: EntityNumber) {
        let kinds: [Solidity] = [.none, .trigger, .trigger, .box, .box, .box, .box, .box]
        world[entity].solidity = kinds[generator.number(below: 8)]
        world[entity].state.model = .none
        let minimum = generator.vector(from: -64, to: 0)
        var box = BoundingBox(from: minimum, to: generator.vector(from: 0, to: 64))
        if generator.number(below: 4) == 0 { box.maximum.z = box.minimum.z * 0.5 }
        if generator.number(below: 16) == 0 {
            box.minimum = generator.vector(from: -900, to: -500)
            box.maximum = generator.vector(from: 500, to: 900)
        }
        world[entity].box = box
        world[entity].state.origin = place(within: 400)
        world[entity].state.angles = generator.vector(from: -360, to: 360)
    }

    /// Links or unlinks one entity.
    private mutating func changeEntity() {
        let entity = Self.number(1 + generator.number(below: Self.count - 1))
        let kind = generator.number(below: 10)
        guard kind != 0 else {
            world.unlink(entity)
            return
        }
        if kind < 4 { makeMover(entity) } else { makeBox(entity) }
        world[entity].flags = ServerFlags(rawValue: Int32(generator.number(below: 8)))
        let owner = generator.number(below: Self.count * 2)
        world[entity].owner = owner < Self.count ? world.reference(to: Self.number(owner)) : nil
        world[entity].isInUse = generator.number(below: 16) != 0
        world.link(entity)
    }

    /// Adds what linking worked out for an entity to the digest.
    ///
    /// - Parameter number: The entity.
    private mutating func addEntity(_ number: EntityNumber) {
        let entity = world[number]
        digest.add(Int(entity.state.solid))
        digest.add(entity.state.oldOrigin)
        digest.add(entity.linkCount)
        digest.add(entity.clusterCount ?? -1)
        for index in 0..<(entity.clusterCount ?? 0) { digest.add(entity.clusters[index]) }
        digest.add(entity.clusters[0])
        digest.add(entity.topNode)
        digest.add(entity.area)
        digest.add(entity.secondArea)
        digest.add(entity.size)
        digest.add(entity.absoluteBox.minimum)
        digest.add(entity.absoluteBox.maximum)
    }

    // MARK: Questions

    /// Asks for the entities in a box.
    private mutating func askBox() {
        let kind: AreaKind = generator.number(below: 2) != 0 ? .solid : .trigger
        let limit = generator.number(below: 8) != 0 ? Self.count : 3
        let middle = place(within: 400)
        let low = generator.vector(from: -300, to: 0)
        let high = generator.vector(from: 0, to: 300)
        let list = world.entities(in: BoundingBox(from: middle + low, to: middle + high), of: kind, limit: limit)
        found += list.count
        digest.add(list.count)
        for entity in list { digest.add(entity.index) }
    }

    /// Asks for a trace, and for the contents at its start.
    private mutating func askTrace() {
        let start = place(within: 400)
        var end = place(within: 400)
        if generator.number(below: 8) == 0 { end = start }
        var box = BoundingBox.point
        if generator.number(below: 2) != 0 {
            box.minimum = generator.vector(from: -32, to: 0)
            box.maximum = generator.vector(from: 0, to: 32)
        }
        let passed = generator.number(below: Self.count * 2)
        let masks: [Contents] = [.solidMask, .playerSolidMask, .monsterSolidMask, .shotMask, .waterMask, .everything]
        let query = TraceQuery(from: start, to: end, box: box, mask: masks[generator.number(below: 6)])
        let contact = world.trace(query, passing: passed < Self.count ? Self.number(passed) : nil)
        hits += contact.entity == .world ? 0 : 1
        digest.add(contact.trace.isAllSolid)
        digest.add(contact.trace.startsSolid)
        digest.add(contact.trace.fraction)
        digest.add(contact.trace.end)
        digest.add(contact.trace.normal)
        digest.add(contact.trace.surface.flags.rawValue)
        digest.add(contact.trace.contents.rawValue)
        digest.add(contact.entity?.index ?? -1)
        digest.add(world.contents(at: start).rawValue)
    }
}

extension SeededGenerator {
    /// Returns a point in a box.
    ///
    /// - Parameter box: The box.
    /// - Returns: The point.
    fileprivate mutating func vector(in box: BoundingBox) -> SIMD3<Float> {
        let x = number(from: box.minimum.x, to: box.maximum.x)
        let y = number(from: box.minimum.y, to: box.maximum.y)
        let z = number(from: box.minimum.z, to: box.maximum.z)
        return SIMD3(x, y, z)
    }
}
