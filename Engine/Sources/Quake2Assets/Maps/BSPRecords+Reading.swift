// SPDX-License-Identifier: GPL-2.0-or-later
// The records of id's qcommon/qfiles.h, field by field.
import Quake2Foundation

extension BinaryReader {
    /// Reads three 16-bit integers, which give the corner of a box.
    ///
    /// - Returns: The corner.
    /// - Throws: `MalformedDataError` if the data ends first.
    fileprivate mutating func readCorner() throws(MalformedDataError) -> SIMD3<Int16> {
        let first = try readInteger(as: Int16.self)
        let second = try readInteger(as: Int16.self)
        return SIMD3(first, second, try readInteger(as: Int16.self))
    }

    /// Reads four single-precision numbers.
    ///
    /// - Returns: The numbers.
    /// - Throws: `MalformedDataError` if the data ends first.
    fileprivate mutating func readFourFloats() throws(MalformedDataError) -> SIMD4<Float> {
        SIMD4(try readVector(), try readFloat())
    }

    /// Reads a place in another lump: a first position, then a count.
    ///
    /// - Parameter type: The type of the two integers.
    /// - Returns: The positions, which still have to be compared with the other lump's size.
    /// - Throws: `MalformedDataError` if the data ends first, or if either number is negative.
    fileprivate mutating func readRange<Value: FixedWidthInteger>(
        of type: Value.Type
    ) throws(MalformedDataError) -> Range<Int> {
        let first = Int(try readInteger(as: type))
        let count = Int(try readInteger(as: type))
        guard first >= 0, count >= 0 else { throw malformed("\(count) from \(first) on is not a range") }
        return first..<first + count
    }
}

extension Plane {
    /// Reads a plane (`dplane_t`).
    ///
    /// - Parameter reader: A reader at the plane.
    /// - Throws: `MalformedDataError` if the data ends first or there is no such kind of plane.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        let normal = try reader.readVector()
        let distance = try reader.readFloat()
        let type = try reader.readInteger(as: Int32.self)
        guard let number = UInt8(exactly: type), let kind = Kind(rawValue: number) else {
            throw reader.malformed("there is no plane of type \(type)")
        }
        self.init(normal: normal, distance: distance, kind: kind)
    }
}

extension BSPNode {
    /// Reads a node.
    ///
    /// - Parameter reader: A reader at the node.
    /// - Throws: `MalformedDataError` if the data ends first.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        plane = Int(try reader.readInteger(as: Int32.self))
        front = Child(number: try reader.readInteger(as: Int32.self))
        back = Child(number: try reader.readInteger(as: Int32.self))
        minimum = try reader.readCorner()
        maximum = try reader.readCorner()
        faces = try reader.readRange(of: UInt16.self)
    }
}

extension BSPTexture {
    /// Reads a texture's place.
    ///
    /// - Parameter reader: A reader at the record.
    /// - Throws: `MalformedDataError` if the data ends first.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        horizontal = try reader.readFourFloats()
        vertical = try reader.readFourFloats()
        flags = SurfaceFlags(rawValue: try reader.readInteger(as: Int32.self))
        value = Int(try reader.readInteger(as: Int32.self))
        name = try reader.readString(length: 32)
        // id's renderers took 0 for the end as well, and so lost the first texture of the list (bug B-3.11).
        let next = Int(try reader.readInteger(as: Int32.self))
        self.next = next < 0 ? nil : next
    }
}

extension BSPFace {
    /// Reads a face.
    ///
    /// - Parameter reader: A reader at the face.
    /// - Throws: `MalformedDataError` if the data ends first or the edges aren't a range.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        plane = Int(try reader.readInteger(as: UInt16.self))
        isOnBack = try reader.readInteger(as: Int16.self) != 0
        let firstEdge = Int(try reader.readInteger(as: Int32.self))
        let edgeCount = Int(try reader.readInteger(as: UInt16.self))
        guard firstEdge >= 0 else { throw reader.malformed("the first edge is \(firstEdge)") }
        edges = firstEdge..<firstEdge + edgeCount
        texture = Int(try reader.readInteger(as: UInt16.self))
        var styles = SIMD4<UInt8>()
        for index in styles.indices { styles[index] = try reader.readInteger(as: UInt8.self) }
        self.styles = styles
        let light = Int(try reader.readInteger(as: Int32.self))
        guard light >= -1 else { throw reader.malformed("the light is at \(light)") }
        lightOffset = light < 0 ? nil : light
    }
}

extension BSPLeaf {
    /// Reads a leaf.
    ///
    /// - Parameter reader: A reader at the leaf.
    /// - Throws: `MalformedDataError` if the data ends first or the cluster is below -1.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        contents = Contents(rawValue: try reader.readInteger(as: Int32.self))
        let cluster = Int(try reader.readInteger(as: Int16.self))
        guard cluster >= -1 else { throw reader.malformed("the cluster is \(cluster)") }
        self.cluster = cluster < 0 ? nil : cluster
        area = Int(try reader.readInteger(as: Int16.self))
        minimum = try reader.readCorner()
        maximum = try reader.readCorner()
        faces = try reader.readRange(of: UInt16.self)
        brushes = try reader.readRange(of: UInt16.self)
    }
}

extension BSPEdge {
    /// Reads an edge.
    ///
    /// - Parameter reader: A reader at the edge.
    /// - Throws: `MalformedDataError` if the data ends first.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        start = Int(try reader.readInteger(as: UInt16.self))
        end = Int(try reader.readInteger(as: UInt16.self))
    }
}

extension BSPModel {
    /// Reads a model.
    ///
    /// - Parameter reader: A reader at the model.
    /// - Throws: `MalformedDataError` if the data ends first or the faces aren't a range.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        minimum = try reader.readVector()
        maximum = try reader.readVector()
        origin = try reader.readVector()
        root = BSPNode.Child(number: try reader.readInteger(as: Int32.self))
        faces = try reader.readRange(of: Int32.self)
    }
}

extension BSPBrush {
    /// Reads a brush.
    ///
    /// - Parameter reader: A reader at the brush.
    /// - Throws: `MalformedDataError` if the data ends first or the sides aren't a range.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        sides = try reader.readRange(of: Int32.self)
        contents = Contents(rawValue: try reader.readInteger(as: Int32.self))
    }
}

extension BSPBrushSide {
    /// Reads a side of a brush.
    ///
    /// - Parameter reader: A reader at the side.
    /// - Throws: `MalformedDataError` if the data ends first or the texture is below -1.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        plane = Int(try reader.readInteger(as: UInt16.self))
        let texture = Int(try reader.readInteger(as: Int16.self))
        guard texture >= -1 else { throw reader.malformed("the texture is \(texture)") }
        self.texture = texture < 0 ? nil : texture
    }
}

extension BSPArea {
    /// Reads an area.
    ///
    /// - Parameter reader: A reader at the area.
    /// - Throws: `MalformedDataError` if the data ends first or the doors aren't a range.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        let count = Int(try reader.readInteger(as: Int32.self))
        let first = Int(try reader.readInteger(as: Int32.self))
        guard first >= 0, count >= 0 else { throw reader.malformed("\(count) from \(first) on is not a range") }
        portals = first..<first + count
    }
}

extension BSPAreaPortal {
    /// Reads one side of a door between areas.
    ///
    /// - Parameter reader: A reader at the record.
    /// - Throws: `MalformedDataError` if the data ends first.
    init(_ reader: inout BinaryReader) throws(MalformedDataError) {
        number = Int(try reader.readInteger(as: Int32.self))
        otherArea = Int(try reader.readInteger(as: Int32.self))
    }
}
