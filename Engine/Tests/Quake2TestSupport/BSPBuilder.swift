// SPDX-License-Identifier: GPL-2.0-or-later

/// A builder of maps, valid or damaged on purpose.
///
/// A new builder holds the smallest map that has something of everything: one empty room of 64 units with a lit
/// floor, solid rock behind it, two areas with a door between them, and two objects. A test then changes one number.
///
/// ```swift
/// var builder = BSPBuilder()
/// builder.put(Int16(99), in: 6, at: 10)  // the floor's texture
/// #expect(throws: MalformedDataError.self) { try BSPFile(builder.bytes, name: "test.bsp") }
/// ```
public struct BSPBuilder: Sendable {
    /// The first four bytes.
    public var magic = "IBSP"

    /// The version in the header.
    public var version: Int32 = 38

    /// The bytes of the nineteen lumps, in id's order.
    public var lumps: [[UInt8]]

    /// The places and lengths that the header gives for single lumps instead of the right ones.
    public var places: [Int: (offset: Int32, length: Int32)] = [:]

    /// Creates the smallest map.
    public init() {
        lumps = Array(repeating: [], count: 19)
        lumps[0] = Array(
            "{\n\"classname\" \"worldspawn\"\n\"sky\" \"unit1_\"\n}\n{\n\"classname\" \"light\"\n}\n\0".utf8)
        lumps[1] = Self.bytes {
            $0.append(floats: [0, 0, 1, 0])
            $0.append(Int32(2))
        }
        lumps[2] = Self.bytes { $0.append(floats: [0, 0, 0, 0, 64, 0, 64, 64, 0, 64, 0, 0]) }
        // One cluster, whose two rows are the same byte.
        lumps[3] = Self.bytes {
            $0.append(integers: [1, 12, 12])
            $0.append(UInt8(1))
        }
        lumps[4] = Self.bytes { node in
            node.append(integers: [0, -2, -1])
            node.append(shorts: [0, 0, 0, 64, 64, 64, 0, 1])
        }
        lumps[5] = Self.bytes { texture in
            texture.append(floats: [1, 0, 0, 0, 0, 1, 0, 0])
            texture.append(integers: [0, 0])
            texture.append(text: "test/floor", paddedTo: 32)
            texture.append(Int32(-1))
        }
        lumps[6] = Self.bytes { face in
            face.append(shorts: [0, 0])
            face.append(Int32(0))
            face.append(shorts: [4, 0])
            face.append(bytes: [0, 255, 255, 255])
            face.append(Int32(0))
        }
        lumps[7] = Array(repeating: 128, count: 5 * 5 * 3)
        lumps[8] = Self.bytes { leaf in
            leaf.append(Int32(1))
            leaf.append(shorts: [-1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
            leaf.append(Int32(0))
            leaf.append(shorts: [0, 1, 0, 0, 0, 64, 64, 64, 0, 1, 0, 1])
        }
        lumps[9] = [0, 0]
        lumps[10] = [0, 0]
        lumps[11] = Self.bytes { $0.append(shorts: [0, 0, 0, 1, 1, 2, 2, 3, 0, 3]) }
        lumps[12] = Self.bytes { $0.append(integers: [1, 2, 3, -4]) }
        lumps[13] = Self.bytes { model in
            model.append(floats: [0, 0, 0, 64, 64, 64, 0, 0, 0])
            model.append(integers: [0, 0, 1])
        }
        lumps[14] = Self.bytes { $0.append(integers: [0, 1, 1]) }
        lumps[15] = Self.bytes { $0.append(shorts: [0, -1]) }
        lumps[16] = Array(repeating: 0, count: 256)
        lumps[17] = Self.bytes { $0.append(integers: [1, 0, 1, 1]) }
        lumps[18] = Self.bytes { $0.append(integers: [1, 1, 1, 0]) }
    }

    /// Overwrites an integer in a lump.
    ///
    /// - Parameters:
    ///   - value: The integer; its type decides how many bytes are written.
    ///   - lump: The lump's position in the header.
    ///   - offset: The place in the lump, in bytes.
    public mutating func put<Value: FixedWidthInteger>(_ value: Value, in lump: Int, at offset: Int) {
        let replacement = Self.bytes { $0.append(value) }
        lumps[lump].replaceSubrange(offset..<offset + replacement.count, with: replacement)
    }

    /// The map as it is on the disk.
    ///
    /// - Complexity: O(*n*), where *n* is the size of the map.
    public var bytes: [UInt8] {
        var file = ByteBuilder()
        file.append(text: magic)
        file.append(version)
        var offset = Int32(8 + 8 * lumps.count)
        for (index, lump) in lumps.enumerated() {
            let place = places[index] ?? (offset, Int32(lump.count))
            file.append(place.offset)
            file.append(place.length)
            offset += Int32((lump.count + 3) / 4 * 4)
        }
        for lump in lumps {
            file.append(bytes: lump)
            file.pad(toMultipleOf: 4)
        }
        return file.bytes
    }

    /// Returns the bytes that a function appends.
    ///
    /// - Parameter build: The function.
    /// - Returns: The bytes.
    private static func bytes(_ build: (inout ByteBuilder) -> Void) -> [UInt8] {
        var builder = ByteBuilder()
        build(&builder)
        return builder.bytes
    }
}
