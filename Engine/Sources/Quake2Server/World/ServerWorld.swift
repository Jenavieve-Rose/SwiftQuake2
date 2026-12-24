// SPDX-License-Identifier: GPL-2.0-or-later
// SV_ClearWorld, SV_LinkEdict and SV_UnlinkEdict of id's server/sv_world.c.
public import Quake2Collision
public import Quake2Foundation
public import Quake2Game
public import Quake2Networking

/// The map with everything that is in it.
///
/// The server makes a world for each map. It holds the shared part of every entity, and knows where each one is, so it
/// can answer what is in a box, what is at a point and what a moving box hits. An entity takes part in this once
/// ``link(_:)`` was called for it, and has to be linked again after each change of its place or shape.
///
/// ```swift
/// var world = ServerWorld(map: map)
/// world[crate].isInUse = true
/// world[crate].solidity = .box
/// world.link(crate)
/// let contact = world.trace(TraceQuery(from: eye, to: target, box: .point, mask: .shotMask), passing: player)
/// ```
public struct ServerWorld: Sendable {
    /// The most leafs that are looked at to find an entity's clusters (`MAX_TOTAL_ENT_LEAFS`).
    private static let leafLimit = 128

    /// The map without the entities.
    public let map: CollisionMap

    /// Every place for an entity, used or not, so that each ``EntityNumber`` leads to one.
    var entities: [SharedEntity]

    /// Where each entity is linked in, or `nil`.
    var links: [AreaTree.Link?]

    /// The entities by their place in the map.
    var tree: AreaTree

    /// Which model of the map each model index stands for, or `nil` for a model of its own file.
    private var brushModels = [Int?](repeating: nil, count: 256)

    /// What the traces need to remember.
    var workspace = TraceWorkspace()

    /// The entities that the trace under way may hit, kept so that its memory is used again.
    var candidates: [EntityNumber] = []

    /// Who moves during ``run(_:hasAirAcceleration:)``, or `nil`.
    var mover: PlayerMove?

    /// The messages that ``takeOutput()`` gives out.
    private var output = ""

    /// A Boolean value that indicates whether the map is still being filled, when its mistakes are worth a message.
    public var isLoading = false

    /// The messages that ``takeDeveloperOutput()`` gives out.
    private var developerOutput = ""

    /// What went wrong in a query so that the level can't go on, or `nil`.
    ///
    /// The server looks at it whenever the game returns, and ends the level.
    public internal(set) var failure: EngineError?

    /// Creates the world of a map with nothing linked into it but the map itself.
    ///
    /// The entities of the last map stay as they were, because the game still reads the players' health from them. It
    /// empties the places itself when it fills the new map, as in id's code.
    ///
    /// - Parameters:
    ///   - map: The map.
    ///   - previous: The world of the last map, or `nil`. References into it lead to nothing in the new one.
    public init(map: CollisionMap, after previous: ServerWorld? = nil) {
        self.map = map
        entities =
            previous?.entities
            ?? (0..<MessageLimits.entityCount).compactMap { EntityNumber($0) }.map { SharedEntity(number: $0) }
        if previous != nil { for index in entities.indices { entities[index].generation &+= 1 } }
        links = Array(repeating: nil, count: entities.count)
        tree = AreaTree(bounds: map.models.first?.bounds ?? .point)
        brushModels[1] = 0
    }

    /// Accesses the shared part of an entity.
    ///
    /// - Parameter number: The entity.
    public subscript(number: EntityNumber) -> SharedEntity {
        _read { yield entities[number.index] }
        _modify { yield &entities[number.index] }
    }

    /// Returns a reference that lasts until the game frees the entity.
    ///
    /// - Parameter number: The entity.
    /// - Returns: The reference.
    public func reference(to number: EntityNumber) -> EntityReference {
        EntityReference(number: number, generation: entities[number.index].generation)
    }

    /// Returns the entity that a reference was made for, or `nil` if the game has freed it since.
    ///
    /// - Parameter reference: The reference, or `nil`.
    /// - Returns: The entity.
    public func entity(_ reference: EntityReference?) -> EntityNumber? {
        guard let reference, entities[reference.number.index].generation == reference.generation else { return nil }
        return reference.number
    }

    /// Says which model of the map a model index stands for.
    ///
    /// - Parameters:
    ///   - index: The place in the server's list of models.
    ///   - model: The number of the model in the map (3 for `*3`), or `nil` for a model of its own file.
    public mutating func setBrushModel(_ index: ModelIndex, to model: Int?) {
        brushModels[Int(index.rawValue)] = model
    }

    /// Returns the model of the map that a model index stands for.
    ///
    /// - Parameter index: The place in the server's list of models.
    /// - Returns: The number of the model in the map, or `nil`.
    public func brushModel(_ index: ModelIndex) -> Int? {
        brushModels[Int(index.rawValue)]
    }

    /// Returns the messages for the console since the last call, and forgets them.
    ///
    /// - Returns: The messages, each with its new line.
    public mutating func takeOutput() -> String {
        defer { output = "" }
        return output
    }

    /// Returns the messages for developers since the last call, and forgets them.
    ///
    /// The console shows them only while the variable `developer` is on.
    ///
    /// - Returns: The messages, each with its new line.
    public mutating func takeDeveloperOutput() -> String {
        defer { developerOutput = "" }
        return developerOutput
    }

    // MARK: Linking

    /// Takes an entity out of the world, so that nothing meets it any more (`SV_UnlinkEdict`).
    ///
    /// - Parameter number: The entity. One that isn't linked stays as it is.
    public mutating func unlink(_ number: EntityNumber) {
        guard let link = links[number.index] else { return }
        tree.remove(number, from: link)
        links[number.index] = nil
    }

    /// Returns whether an entity is in the world, where others can touch or notice it.
    ///
    /// - Parameter number: The entity.
    /// - Returns: `true` if it is.
    public func isLinked(_ number: EntityNumber) -> Bool { links[number.index] != nil }

    /// Puts an entity where its state says it is (`SV_LinkEdict`).
    ///
    /// The map itself and places without an entity are only unlinked.
    ///
    /// - Parameter number: The entity.
    public mutating func link(_ number: EntityNumber) {
        unlink(number)
        guard number != .world, entities[number.index].isInUse else { return }
        let touched = entities[number.index].updateBoxes { [map] box in
            map.leafs(touching: box, limit: Self.leafLimit)
        }
        let extraAreas = entities[number.index].updateVisibility(
            touched.leafs.map { map.leafs[$0] }, topNode: touched.topNode,
            isCut: touched.leafs.count >= Self.leafLimit)
        if isLoading, extraAreas > 0 {
            let place = entities[number.index].absoluteBox.minimum
            let text = "\(place.x.fixedPointText) \(place.y.fixedPointText) \(place.z.fixedPointText)"
            developerOutput += String(repeating: "Object touching 3 areas at \(text)\n", count: extraAreas)
        }
        if entities[number.index].linkCount == 0 {
            entities[number.index].state.oldOrigin = entities[number.index].state.origin
        }
        entities[number.index].linkCount += 1
        guard let kind = entities[number.index].solidity.kind else { return }
        links[number.index] = tree.insert(number, box: entities[number.index].absoluteBox, kind: kind)
    }

    // MARK: Entities in a box

    /// Returns the linked entities whose boxes touch a box (`SV_AreaEdicts`).
    ///
    /// - Parameters:
    ///   - box: The box in the map.
    ///   - kind: Whether those that stop things are wanted, or the triggers.
    ///   - limit: The most entities to return. If there are more, a message goes to the console.
    /// - Returns: The entities in the order in which id's server finds them.
    public mutating func entities(
        in box: BoundingBox, of kind: AreaKind, limit: Int = MessageLimits.entityCount
    ) -> [EntityNumber] {
        var found: [EntityNumber] = []
        collect(&found, in: box, of: kind, limit: limit)
        return found
    }

    /// Adds the linked entities whose boxes touch a box to a list.
    ///
    /// - Parameters:
    ///   - found: The list.
    ///   - box: The box in the map.
    ///   - kind: Which entities are wanted.
    ///   - limit: The length at which the list is full.
    mutating func collect(_ found: inout [EntityNumber], in box: BoundingBox, of kind: AreaKind, limit: Int) {
        var notices = 0
        tree.visitLists(in: box, of: kind) { list in
            for number in list {
                guard entities[number.index].solidity != .none, entities[number.index].absoluteBox.touches(box) else {
                    continue
                }
                guard found.count < limit else {
                    notices += 1
                    return false
                }
                found.append(number)
            }
            return true
        }
        if notices > 0 { output += String(repeating: "SV_AreaEdicts: MAXCOUNT\n", count: notices) }
    }
}

extension BoundingBox {
    /// Returns whether two boxes share at least a point.
    ///
    /// - Parameter other: The other box.
    /// - Returns: `true` if they touch or overlap.
    fileprivate func touches(_ other: BoundingBox) -> Bool {
        !(minimum.x > other.maximum.x || minimum.y > other.maximum.y || minimum.z > other.maximum.z
            || maximum.x < other.minimum.x || maximum.y < other.minimum.y || maximum.z < other.minimum.z)
    }
}

extension Solidity {
    /// Which of the world's lists holds such an entity, or `nil` if nothing can meet it.
    var kind: AreaKind? {
        switch self {
        case .none: nil
        case .trigger: .trigger
        case .box, .brushModel: .solid
        }
    }
}
