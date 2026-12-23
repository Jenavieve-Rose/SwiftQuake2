// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Collision
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Traces in retail maps", .tags(.retailData, .parity), .enabled(if: RetailData.isAvailable))
struct RetailTraceTests {
    /// The maps of the capture, each with its game and its seed.
    static let maps = [
        ("maps/base1.bsp", "baseq2", 0x4200), ("maps/strike.bsp", "baseq2", 0x4201),
        ("maps/rhangar1.bsp", "rogue", 0x4202),
    ]

    @Test("T4.2: seeded traces, turned and moved models, contents and leafs, bit for bit", arguments: maps)
    func everyRow(name: String, game: String, seed: Int) throws {
        let rows = try Fixture(named: "reference-traces.tsv").rows.filter { $0[0] == name }
        var queries = try SeededQueries(
            file: RetailMaps().file(named: name, of: game), generator: SeededGenerator(seed: UInt64(seed)))
        #expect(rows.count == 18)
        for row in rows {
            let result = queries.row(ofKind: row[1])
            #expect(result == Array(row[3...]), "\(row[1]) \(row[2])")
        }
    }
}

/// The queries of `collision_queries.c`, asked of the port.
private struct SeededQueries {
    /// The map.
    let map: CollisionMap

    /// The names of its surfaces.
    let names: [[UInt8]]

    /// The box around the whole map.
    let bounds: BoundingBox

    /// The source of the queries.
    var generator: SeededGenerator

    /// What the traces need to remember.
    var workspace = TraceWorkspace()

    /// What the current row's queries gave.
    var digest = CollisionDigest()

    /// How many of them hit something, or were visible.
    var hits = 0

    /// How many of them began in something solid, or touched more than one leaf.
    var starts = 0

    /// Prepares a map.
    ///
    /// - Parameters:
    ///   - file: The map as it is in the file.
    ///   - generator: The source of the queries.
    init(file: BSPFile, generator: SeededGenerator) {
        map = CollisionMap(file)
        names = RetailMaps.surfaceNames(of: file)
        bounds = map.models[0].bounds
        self.generator = generator
    }

    /// Asks the queries of the next row.
    ///
    /// - Parameter kind: The kind that the capture gives.
    /// - Returns: The row's last three columns.
    mutating func row(ofKind kind: String) -> [String] {
        digest = CollisionDigest()
        hits = 0
        starts = 0
        for _ in 0..<(kind == "box" ? 1000 : 250) {
            switch kind {
            case "box": askBox()
            case "model": askModel()
            default: askLeafs()
            }
        }
        return [String(hits), String(starts), digest.text]
    }

    /// Returns a point in the map, empty unless sixteen tries find only rock.
    ///
    /// - Returns: The point.
    private mutating func point() -> SIMD3<Float> {
        var point = SIMD3<Float>.zero
        for _ in 0..<16 {
            point = generator.point(in: bounds)
            if map.contents(at: point) == [] { break }
        }
        return point
    }

    /// Returns what stops a trace.
    ///
    /// - Returns: One of six masks.
    private mutating func mask() -> Contents {
        let masks: [Contents] = [.solidMask, .playerSolidMask, .monsterSolidMask, .shotMask, .waterMask, .everything]
        return masks[generator.number(below: 6)]
    }

    /// Counts a trace and adds it to the digest.
    ///
    /// - Parameter trace: The result.
    private mutating func count(_ trace: TraceResult) {
        hits += trace.fraction < 1 ? 1 : 0
        starts += trace.startsSolid ? 1 : 0
        digest.add(trace, names: names)
    }

    /// Sweeps one box through the world.
    private mutating func askBox() {
        let start = point()
        let box = generator.box()
        var end = start
        let way = generator.number(below: 8)
        if way == 1 {
            let axis = generator.number(below: 3)
            end[axis] = start[axis] + generator.number(from: -1024, to: 1024)
        } else if way > 1 {
            end = start + generator.vector(from: way < 4 ? -64 : -2048, to: way < 4 ? 64 : 2048)
        }
        count(map.trace(TraceQuery(from: start, to: end, box: box, mask: mask()), using: &workspace))
    }

    /// Sweeps one box past a model or a monster's box that has been moved and turned.
    private mutating func askModel() {
        let shape: CollisionShape
        var center = SIMD3<Float>.zero
        if generator.number(below: 4) == 0 {
            let minimum = generator.vector(from: -64, to: 0)
            shape = .box(BoundingBox(from: minimum, to: generator.vector(from: 0, to: 64)))
        } else {
            let model = 1 + generator.number(below: map.models.count - 1)
            shape = .model(model)
            center = (map.models[model].bounds.minimum + map.models[model].bounds.maximum) * 0.5
        }
        let origin = generator.vector(from: -64, to: 64)
        var angles = SIMD3<Float>.zero
        switch generator.number(below: 4) {
        case 1:
            let axis = generator.number(below: 3)
            angles[axis] = Float(90 * generator.number(below: 4))
        case 2:
            let axis = generator.number(below: 3)
            angles[axis] = generator.number(from: -360, to: 360)
        case 3: angles = generator.vector(from: -360, to: 360)
        default: break
        }
        let start = center + origin + generator.vector(from: -160, to: 160)
        let reach: Float = generator.number(below: 4) != 0 ? 24 : 160
        var end = center + origin + generator.vector(from: -reach, to: reach)
        if generator.number(below: 8) == 0 { end = start }
        let box = generator.box()
        let placement = Placement(origin: origin, angles: angles)
        let query = TraceQuery(from: start, to: end, box: box, mask: mask())
        count(map.trace(query, against: shape, placedAt: placement, using: &workspace))
        digest.add(map.contents(at: start, in: shape, placedAt: placement).rawValue)
    }

    /// Asks for the leafs that a box touches, and whether they can be seen and heard from somewhere.
    private mutating func askLeafs() {
        let place = point()
        let box = generator.box().offset(by: place)
        let leaf = map.leaf(at: place)
        digest.add(leaf)
        digest.add(map.contents(at: place).rawValue)
        digest.add(map.leafs[leaf].area)
        let touched = map.leafs(touching: box, limit: generator.number(below: 2) != 0 ? 128 : 4)
        for leaf in touched.leafs { digest.add(leaf) }
        digest.add(touched.topNode ?? -1)
        let cluster = map.leafs[map.leaf(at: point())].cluster
        let isSeen = map.isAnyLeaf(below: touched.topNode, in: map.clusters(from: cluster, by: .sight))
        digest.add(isSeen)
        hits += isSeen ? 1 : 0
        starts += touched.leafs.count > 1 ? 1 : 0
        digest.add(map.isAnyLeaf(below: touched.topNode, in: map.clusters(from: cluster, by: .hearing)))
    }
}
