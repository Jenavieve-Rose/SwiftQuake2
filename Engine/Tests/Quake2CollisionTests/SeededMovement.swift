// SPDX-License-Identifier: GPL-2.0-or-later
// What collision_movement.c and collision_spots.c of the reference do, with the port's movement.
import Quake2Assets
import Quake2Collision
import Quake2Foundation
import Quake2TestSupport

/// A door, a lift or a monster's box near the player (`mover_t`).
struct Mover {
    /// What it is.
    let shape: CollisionShape

    /// Where it is now.
    var placement: Placement

    /// How far it goes in a second.
    let velocity: SIMD3<Float>
}

/// What the player meets: the map as 1, then the movers from 2 up.
struct SeededWorld: MovementWorld {
    /// The map.
    let map: CollisionMap

    /// The doors, lifts and boxes.
    var movers: [Mover] = []

    /// What the traces need to remember.
    var workspace = TraceWorkspace()

    /// The number of movers, of which the last two are boxes.
    private static let moverCount = 5

    mutating func trace(from start: SIMD3<Float>, to end: SIMD3<Float>, box: BoundingBox) -> MovementContact<Int> {
        let query = TraceQuery(from: start, to: end, box: box, mask: .playerSolidMask)
        let first = map.trace(query, using: &workspace)
        var best = MovementContact(trace: first, entity: first.fraction < 1 ? 1 : nil)
        for index in movers.indices where !best.trace.isAllSolid {
            var trace = map.trace(
                query, against: movers[index].shape, placedAt: movers[index].placement, using: &workspace)
            guard trace.isAllSolid || trace.startsSolid || trace.fraction < best.trace.fraction else { continue }
            trace.startsSolid = trace.startsSolid || best.trace.startsSolid
            best = MovementContact(trace: trace, entity: 2 + index)
        }
        return best
    }

    mutating func contents(at point: SIMD3<Float>) -> Contents {
        var contents = map.contents(at: point)
        for mover in movers {
            guard case .model = mover.shape else { continue }
            contents.formUnion(map.contents(at: point, in: mover.shape, placedAt: mover.placement))
        }
        return contents
    }

    /// Puts movers near a place (`place_movers`).
    ///
    /// - Parameters:
    ///   - center: The place.
    ///   - generator: The source of the numbers.
    mutating func placeMovers(near center: SIMD3<Float>, using generator: inout SeededGenerator) {
        movers = (0..<Self.moverCount).map { index in
            let way = generator.number(below: 3)
            var shape = CollisionShape.box(BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32)))
            var bounds = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
            var angles = SIMD3<Float>.zero
            let isModel = index < Self.moverCount - 2 && map.models.count > 1
            if isModel {
                let model = 1 + generator.number(below: map.models.count - 1)
                shape = .model(model)
                bounds = map.models[model].bounds
                if generator.number(below: 4) == 0 { angles.y = generator.number(from: -180, to: 180) }
            }
            var origin = generator.vector(from: -160, to: 160)
            if way == 0, isModel {
                origin = .zero
            } else {
                origin = origin + center - (bounds.minimum + bounds.maximum) * 0.5
                if way == 1 { origin.z = center.z - 25 - bounds.maximum.z }
            }
            let velocity = generator.vector(from: -200, to: 200)
            return Mover(shape: shape, placement: Placement(origin: origin, angles: angles), velocity: velocity)
        }
    }

    /// Moves the movers on, to and fro (`move_movers`).
    ///
    /// - Parameters:
    ///   - step: The number of the command.
    ///   - seconds: How long it took.
    mutating func moveMovers(step: Int, seconds: Float) {
        let sign: Float = step / 25 % 2 == 1 ? -1 : 1
        for index in movers.indices { movers[index].placement.origin += sign * movers[index].velocity * seconds }
    }
}

/// The places at which the captures put the player (`collision_spots.c`).
struct SeededSpots {
    /// A place and the direction to look in.
    typealias Spot = (origin: SIMD3<Float>, yaw: Float)

    /// The places of the map's objects.
    private let placed: [Spot]

    /// The brushes that move a player in their own way.
    private let special: [(box: BoundingBox, contents: Contents)]

    /// Finds the places of a map.
    ///
    /// - Parameter file: The map.
    /// - Throws: `MalformedDataError` if the text of the objects can't be split.
    init(_ file: BSPFile) throws(MalformedDataError) {
        placed = try file.entities().compactMap { entity in
            let numbers = (entity["origin"] ?? "").split(separator: " ").compactMap { Float($0) }
            guard numbers.count == 3 else { return nil }
            return (SIMD3(numbers[0], numbers[1], numbers[2]), Float(entity["angle"] ?? "0") ?? 0)
        }
        special = file.brushes.filter { !$0.contents.isDisjoint(with: [.ladder, .waterMask, .currentMask]) }.map {
            var minimum = SIMD3<Float>.zero
            var maximum = SIMD3<Float>.zero
            for side in file.brushSides[$0.sides] {
                let plane = file.planes[side.plane]
                for axis in 0..<3 {
                    if plane.normal[axis] == 1 { maximum[axis] = plane.distance }
                    if plane.normal[axis] == -1 { minimum[axis] = -plane.distance }
                }
            }
            return (BoundingBox(from: minimum, to: maximum), $0.contents)
        }
    }

    /// Returns one of the places (`random_spot`).
    ///
    /// - Parameter generator: The source of the numbers.
    /// - Returns: The place.
    func spot(using generator: inout SeededGenerator) -> Spot {
        if special.isEmpty || generator.number(below: 3) == 0 {
            return placed[generator.number(below: placed.count)]
        }
        let (box, contents) = special[generator.number(below: special.count)]
        var origin = (box.minimum + box.maximum) * 0.5
        var yaw: Float = 0
        if contents.contains(.ladder) {
            let axis = generator.number(below: 2)
            let isAhead = generator.number(below: 2) == 1
            origin[axis] = isAhead ? box.maximum[axis] + 17 : box.minimum[axis] - 17
            yaw = axis == 1 ? (isAhead ? 270 : 90) : (isAhead ? 180 : 0)
        } else if contents.isDisjoint(with: .waterMask) || generator.number(below: 3) == 0 {
            origin.z = box.maximum.z + 24.25
        }
        return (origin, yaw)
    }
}

extension CollisionDigest {
    /// Adds everything that a command gave (`add_result`).
    ///
    /// - Parameter result: The result.
    mutating func add(_ result: MovementResult<Int>) {
        let state = result.state
        add(Int(state.kind.rawValue))
        for axis in 0..<3 {
            add(Int(state.origin[axis]))
            add(Int(state.velocity[axis]))
            add(Int(state.angleOffsets[axis]))
        }
        add(Int(state.flags.rawValue))
        add(Int(state.timer))
        add(Int(state.gravity))
        add(result.touched.count)
        for index in 0..<result.touched.count { add(result.touched[index] ?? 0) }
        add(result.viewAngles)
        add(result.viewHeight)
        add(result.box.minimum)
        add(result.box.maximum)
        add(result.ground ?? 0)
        add(result.liquid.rawValue)
        add(result.liquidDepth)
    }
}
