// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2TestSupport
import Testing

@Suite("Byte builder")
struct ByteBuilderTests {
    @Test("Integers and floats are little-endian")
    func numbers() {
        var builder = ByteBuilder()
        builder.append(UInt8(0xAB))
        builder.append(Int16(-2))
        builder.append(Int32(0x0102_0304))
        builder.append(Float(1))
        #expect(builder.bytes == [0xAB, 0xFE, 0xFF, 4, 3, 2, 1, 0, 0, 0x80, 0x3F])
    }

    @Test("Text is one byte a character, and a field may be filled exactly")
    func text() {
        var builder = ByteBuilder()
        builder.append(text: "a\u{FF}")
        builder.append(text: "bc", paddedTo: 4)
        builder.append(text: "defg", paddedTo: 4)
        #expect(builder.bytes == [0x61, 0xFF, 0x62, 0x63, 0, 0] + Array("defg".utf8))
    }

    @Test("Padding stops at the next multiple, and a value can be filled in later")
    func paddingAndReplacing() {
        var builder = ByteBuilder()
        builder.append(Int32(0))
        builder.append(bytes: [1])
        builder.pad(toMultipleOf: 4)
        builder.pad(toMultipleOf: 4)
        builder.replace(at: 0, with: 8)
        #expect(builder.bytes == [8, 0, 0, 0, 1, 0, 0, 0])
    }
}
