// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Binary data")
struct BinaryDataTests {
    @Test("What a writer writes, a reader reads")
    func roundTrip() throws {
        var writer = ByteWriter()
        writer.append(Int16(-2))
        writer.append(UInt32(0xDEAD_BEEF))
        writer.append(Float(1.5))
        writer.append(SIMD3<Float>(1, -2, 3))
        writer.append("caf\u{E9}", length: 8)
        writer.append(contentsOf: [7, 8, 9])
        #expect(writer.bytes.prefix(6) == [0xFE, 0xFF, 0xEF, 0xBE, 0xAD, 0xDE])

        var reader = BinaryReader(writer.bytes, file: "test")
        #expect(try reader.readInteger(as: Int16.self) == -2)
        #expect(try reader.readInteger(as: UInt32.self) == 0xDEAD_BEEF)
        #expect(try reader.readFloat() == 1.5)
        #expect(try reader.readVector() == SIMD3(1, -2, 3))
        #expect(try reader.readString(length: 8) == "caf\u{E9}")
        #expect(try Array(reader.readBytes(3)) == [7, 8, 9])
        #expect(reader.remainingCount == 0)
    }

    @Test("Reading past the end names the file, the section and the place")
    func truncated() {
        var reader = BinaryReader([1, 2, 3], file: "maps/base1.bsp", section: "header")
        let expected = MalformedDataError(
            file: "maps/base1.bsp", section: "header", offset: 0, reason: .truncated(needed: 4, available: 3))
        #expect(throws: expected) { try reader.readInteger(as: Int32.self) }
        #expect(expected.description == "maps/base1.bsp: header at byte 0: needs 4 bytes, but 3 are left")
        #expect(reader.remainingCount == 3)
    }

    @Test("A subreader sees its own part only, and reports places in the whole file")
    func subreader() throws {
        let reader = BinaryReader(Array(0..<20), file: "f")
        var part = try reader.subreader(at: 8, count: 4, section: "part")
        #expect(try part.readInteger(as: UInt8.self) == 8)
        try part.seek(to: 3)
        #expect(try part.readInteger(as: UInt8.self) == 11)
        let expected = MalformedDataError(
            file: "f", section: "part", offset: 12, reason: .truncated(needed: 1, available: 0))
        #expect(throws: expected) { try part.readInteger(as: UInt8.self) }
        #expect(throws: MalformedDataError.self) { try part.seek(to: 5) }
        #expect(part.malformed("odd").offset == 12)
    }

    @Test("Offsets and counts from a hostile file are refused", arguments: [(-1, 4), (0, -1), (17, 4), (.max, .max)])
    func hostileRange(offset: Int, count: Int) {
        let reader = BinaryReader(Array(0..<20), file: "f")
        #expect(throws: MalformedDataError.self) { try reader.subreader(at: offset, count: count, section: "s") }
    }

    @Test("Bytes and text turn into each other, whatever the byte")
    func latin1() {
        let all = Array(UInt8.min...UInt8.max)
        #expect(String(latin1: all).latin1Bytes == all)
        #expect("a\u{20AC}b".latin1Bytes == Array("a?b".utf8))
        #expect(String(latin1Until0: [65, 66, 0, 67]) == "AB")
    }
}
