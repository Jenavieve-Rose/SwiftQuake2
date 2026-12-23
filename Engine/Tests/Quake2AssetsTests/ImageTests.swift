// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Pictures and textures")
struct ImageTests {
    /// Returns a PCX picture.
    ///
    /// - Parameters:
    ///   - width: The width.
    ///   - height: The height.
    ///   - packed: The packed pixels.
    /// - Returns: The file. Colour *i* of its palette is (*i*, 1, 2).
    static func pcx(_ width: Int, _ height: Int, _ packed: [UInt8]) -> [UInt8] {
        var file = ByteBuilder()
        file.append(bytes: [10, 5, 1, 8])
        file.append(shorts: [0, 0, Int16(width - 1), Int16(height - 1)])
        file.append(bytes: Array(repeating: 0, count: 116))
        file.append(bytes: packed + [12])
        for color in 0..<256 { file.append(bytes: [UInt8(color), 1, 2]) }
        return file.bytes
    }

    @Test("3.2: runs, single pixels and the palette")
    func pcx() throws {
        // Two rows of four: a run of three and a one; then a run of one for a colour above 191, and a run too long.
        let bytes = Self.pcx(4, 2, [0xC3, 7, 9, 0xC1, 200, 0xC0, 50, 0xC3, 1])
        let picture = try PCXImage(bytes, name: "test.pcx")
        #expect([picture.width, picture.height] == [4, 2])
        #expect(picture.pixels == [7, 7, 7, 9, 200, 1, 1, 1])
        #expect(picture.palette[200] == SIMD4(200, 1, 2, 255))
        #expect(picture.palette[255] == SIMD4(255, 1, 2, 0))
    }

    @Test("3.2: a run is cut at the end of its row, but may not leave the picture (B-3.1)")
    func longRuns() throws {
        #expect(try PCXImage(Self.pcx(2, 2, [0xC3, 5, 6, 7]), name: "").pixels == [5, 5, 6, 7])
        #expect(throws: MalformedDataError.self) { try PCXImage(Self.pcx(2, 2, [0xC2, 5, 6, 0xC2, 7]), name: "") }
    }

    @Test("B-3.1: a PCX of another kind, too large, or cut short")
    func damagedPCX() {
        var files = [Self.pcx(641, 1, []), Self.pcx(1, 481, []), Self.pcx(0, 1, []), [], [10, 5, 1, 8]]
        for index in 0..<4 {
            files.append(Self.pcx(1, 1, [1]))
            files[files.count - 1][index] = 0
        }
        // The pixels may run into the palette, as in id's code, but not past the end of the file.
        files.append(Self.pcx(640, 480, []))
        files.append(Array(Self.pcx(1, 1, [1]).prefix(700)))
        for file in files { #expect(throws: MalformedDataError.self) { try PCXImage(file, name: "") } }
    }

    @Test("3.2: the tables for light and mixing")
    func colorMap() throws {
        var packed: [UInt8] = []
        for row in 0..<320 { for column in 0..<256 { packed += [0xC1, UInt8((row + column) % 256)] } }
        let map = try ColorMap(Self.pcx(256, 320, packed), name: ColorMap.fileName)
        #expect(map.shade(5, row: 63) == 68)
        #expect(map.blend(10, 3) == UInt8((64 + 10 + 3) % 256))
        #expect(map.palette[9].x == 9)
        #expect(throws: MalformedDataError.self) { try ColorMap(Self.pcx(2, 1, [1, 2]), name: "") }
        var table = Array(repeating: UInt8(0), count: 65_536)
        table[3 | 5 << 5 | 7 << 11] = 99
        #expect(try InverseColorTable(table, name: "").index(red: 3, green: 5, blue: 7) == 99)
        #expect(throws: MalformedDataError.self) { try InverseColorTable(Array(table.dropLast()), name: "") }
    }

    /// Returns a texture of 32 by 16 pixels.
    ///
    /// - Parameters:
    ///   - width: The width that the header gives.
    ///   - offset: Where the header puts the last of the four sizes, or `nil` for the right place.
    /// - Returns: The file. The sizes are filled with 1, 2, 3 and 4.
    static func wal(width: Int32 = 32, lastOffset offset: Int32? = nil) -> [UInt8] {
        var file = ByteBuilder()
        file.append(text: "e1u1/test", paddedTo: 32)
        file.append(integers: [width, 16, 100, 612, 740, offset ?? 772])
        file.append(text: "e1u1/+1test", paddedTo: 32)
        file.append(integers: [0x81, 0x1000_0001, 300])
        for level in 0..<4 { file.append(bytes: Array(repeating: UInt8(level + 1), count: 512 >> (level * 2))) }
        return file.bytes
    }

    @Test("3.3: a texture's four sizes, its flags and the next of its animation")
    func wal() throws {
        let texture = try WALTexture(Self.wal(), name: "textures/e1u1/test.wal")
        #expect([texture.width, texture.height] == [32, 16])
        #expect(texture.levels.map(\.count) == [512, 128, 32, 8])
        #expect(texture.levels.map { Set($0) } == [[1], [2], [3], [4]])
        #expect(texture.name == "e1u1/test" && texture.nextName == "e1u1/+1test")
        #expect(texture.flags == [.light, .noDraw] && texture.contents == [.solid, .translucent])
        #expect(texture.value == 300)
    }

    @Test("B-3.2: a texture with a wrong size or place")
    func damagedWAL() {
        for width in [0, 8, 48, -16, 1 << 20, Int32.max - 15] {
            #expect(throws: MalformedDataError.self) { try WALTexture(Self.wal(width: width), name: "") }
        }
        for offset in [773, -1, Int32.max] {
            #expect(throws: MalformedDataError.self) { try WALTexture(Self.wal(lastOffset: offset), name: "") }
        }
        #expect(throws: MalformedDataError.self) { try WALTexture(Array(Self.wal().prefix(99)), name: "") }
    }

    /// Returns a TGA picture of 2 by 2 pixels with a comment of three bytes.
    ///
    /// - Parameters:
    ///   - type: The type.
    ///   - bitCount: The number of bits for each pixel.
    ///   - height: The height.
    ///   - pixels: The bytes after the comment.
    /// - Returns: The file.
    static func tga(_ type: UInt8, _ bitCount: UInt8, height: Int16 = 2, _ pixels: [UInt8]) -> [UInt8] {
        var file = ByteBuilder()
        file.append(bytes: [3, 0, type, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        file.append(shorts: [2, height])
        file.append(bytes: [bitCount, 0, 9, 9, 9] + pixels)
        return file.bytes
    }

    @Test("3.4: plain pictures of 24 and 32 bits, whose rows go up")
    func plainTGA() throws {
        let small = try TGAImage(Self.tga(2, 24, [3, 2, 1, 6, 5, 4, 9, 8, 7, 12, 11, 10]), name: "")
        #expect(small.pixels == [[7, 8, 9, 255], [10, 11, 12, 255], [1, 2, 3, 255], [4, 5, 6, 255]])
        let bytes = Self.tga(2, 32, [3, 2, 1, 0, 6, 5, 4, 50, 9, 8, 7, 100, 12, 11, 10, 200])
        #expect(try TGAImage(bytes, name: "").pixels.map(\.w) == [100, 200, 0, 50])
    }

    @Test("3.4: a packed picture, whose runs go on from row to row and past the end")
    func packedTGA() throws {
        // Three of one colour, then a packet of five single ones of which only the first has a place.
        let picture = try TGAImage(Self.tga(10, 24, [0x82, 3, 2, 1, 4, 6, 5, 4]), name: "")
        #expect(picture.pixels == [[1, 2, 3, 255], [4, 5, 6, 255], [1, 2, 3, 255], [1, 2, 3, 255]])
        #expect(try TGAImage(Self.tga(10, 32, [0xFF, 3, 2, 1, 77]), name: "").pixels.allSatisfy { $0.w == 77 })
    }

    @Test("B-3.2, B-3.7: a TGA of another kind, or cut short")
    func damagedTGA() {
        let plain = Array(repeating: UInt8(0), count: 16)
        var files = [Self.tga(1, 24, plain), Self.tga(3, 24, plain), Self.tga(2, 16, plain), Self.tga(2, 8, plain)]
        files += [Self.tga(2, 24, Array(plain.prefix(11))), Self.tga(10, 24, [0x82, 3, 2, 1, 0, 6, 5])]
        files += [Self.tga(2, 24, height: 0, plain), Self.tga(10, 32, height: -1, plain), [], [0, 0, 2]]
        var mapped = Self.tga(2, 24, plain)
        mapped[1] = 1
        for file in files + [mapped] { #expect(throws: MalformedDataError.self) { try TGAImage(file, name: "") } }
    }
}
