// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@Suite("Message primitives", .tags(.parity))
struct PrimitiveTests {
    /// The rows of the capture with one kind of value.
    ///
    /// - Parameter kind: What the first column says.
    /// - Returns: The other two columns of each row: the value, and what id's code made of it.
    /// - Throws: An error if the capture can't be read.
    private static func rows(_ kind: String) throws -> [(value: String, result: String)] {
        let rows = try Fixture(named: "reference-primitives.tsv").rows.filter { $0[0] == kind }
        try #require(!rows.isEmpty)
        return rows.map { ($0[1], $0[2]) }
    }

    /// Returns the number that has the given bits.
    ///
    /// - Parameter bits: The bits as eight hexadecimal digits.
    /// - Returns: The number.
    /// - Throws: An error if they aren't.
    private static func number(_ bits: some StringProtocol) throws -> Float {
        Float(bitPattern: try #require(UInt32(bits, radix: 16)))
    }

    @Test("T5.1: integers of one, two and four bytes keep their low bits")
    func integers() throws {
        for row in try Self.rows("integers") {
            let value = try #require(Int32(row.value))
            var message = MessageWriter()
            message.write(Int8(truncatingIfNeeded: value))
            message.write(UInt8(truncatingIfNeeded: value))
            message.write(Int16(truncatingIfNeeded: value))
            message.write(value)
            #expect(message.bytes.hexadecimal == row.result, "\(value)")
        }
    }

    @Test("T5.1: numbers, coordinates and angles at and beside the steps they are sent in")
    func numbers() throws {
        for row in try Self.rows("numbers") {
            let value = try Self.number(row.value)
            var message = MessageWriter()
            message.write(value)
            message.writeCoordinate(value)
            message.writeAngle(value)
            message.writePreciseAngle(value)
            #expect(message.bytes.hexadecimal == row.result, "\(value)")
        }
    }

    @Test("T5.1: a direction becomes the number of the nearest one in id's table")
    func directions() throws {
        for row in try Self.rows("directions") {
            var message = MessageWriter()
            if row.value == "none" {
                message.writeDirection(nil)
            } else {
                let parts = try row.value.split(separator: " ").map { try Self.number($0) }
                message.writeDirection(SIMD3(parts[0], parts[1], parts[2]))
            }
            #expect(message.bytes.hexadecimal == row.result, "\(row.value)")
        }
    }

    @Test("Every direction of the table is written as its own number")
    func tableDirections() {
        for index in 0..<ByteDirections.count {
            var message = MessageWriter()
            message.writeDirection(ByteDirections.vectors[index])
            #expect(message.bytes == [UInt8(index)])
        }
    }

    /// The texts of `network_primitives.c`.
    private static let texts: [[UInt8]] = [
        [], Array("base1".utf8), Array("two\nlines".utf8), [255] + Array("after".utf8),
        Array("caf".utf8) + [0xE9, 0x20, 0x80, 0xFE], [0x61, 255],
    ]

    @Test("T5.1, B-5.3: a text ends at its zero, and nowhere else")
    func text() throws {
        for row in try Self.rows("texts") {
            let text = String(latin1: Self.texts[try #require(Int(row.value))])
            var message = MessageWriter()
            message.write(text)
            message.write(UInt8(77))
            #expect(message.bytes.hexadecimal == row.result)
            var reader = MessageReader(message.bytes)
            #expect(try reader.readText() == text)
            #expect(try reader.readInteger(as: UInt8.self) == 77)
        }
    }

    @Test("T5.1: a line ends at its line feed or at the text's zero")
    func lines() throws {
        for row in try Self.rows("lines read") {
            var message = MessageWriter()
            message.write(String(latin1: Self.texts[try #require(Int(row.value))]))
            message.write(UInt8(77))
            var reader = MessageReader(message.bytes)
            let line = try reader.readLine()
            #expect("\(line.latin1Bytes.count) \(reader.position)" == row.result)
        }
    }

    @Test("T5.1: what every byte and every short is read as")
    func readings() throws {
        var bytes = CaptureDigest()
        for value in UInt8.min...UInt8.max {
            var character = MessageReader([value])
            bytes.add(Int(try character.readInteger(as: Int8.self)))
            var angle = MessageReader([value])
            bytes.add(try angle.readAngle())
            var direction = MessageReader([value])
            if value < ByteDirections.count {
                bytes.add(try direction.readDirection())
            } else {
                #expect(throws: MalformedDataError.self) { try direction.readDirection() }
            }
        }
        #expect(bytes.text == (try Self.rows("bytes read")[0].result))
        var shorts = CaptureDigest()
        for value in UInt16.min...UInt16.max {
            let pair = [UInt8(truncatingIfNeeded: value), UInt8(truncatingIfNeeded: value >> 8)]
            var integer = MessageReader(pair)
            shorts.add(Int(try integer.readInteger(as: Int16.self)))
            var coordinate = MessageReader(pair)
            shorts.add(try coordinate.readCoordinate())
            var angle = MessageReader(pair)
            shorts.add(try angle.readPreciseAngle())
        }
        #expect(shorts.text == (try Self.rows("shorts read")[0].result))
    }

    @Test("T5.1: 10,000 seeded values of each kind")
    func seededValues() throws {
        var generator = SeededGenerator(seed: 0x5100)
        var digest = CaptureDigest()
        for _ in 0..<10_000 {
            let place = generator.vector(from: -4096, to: 4096)
            let direction = generator.vector(from: -1, to: 1)
            var message = MessageWriter()
            message.writePosition(place)
            message.writeCoordinate(generator.number(from: -20_000, to: 20_000))
            message.writeAngle(generator.number(from: -720, to: 720))
            message.writePreciseAngle(generator.number(from: -720, to: 720))
            message.writeDirection(direction)
            message.write(Int32(truncatingIfNeeded: generator.next()))
            message.write(generator.number(from: -1, to: 1))
            digest.add(message.bytes)
        }
        #expect(digest.text == (try Self.rows("seeded values")[0].result))
    }

    @Test(
        "A number of 32 bits keeps every one of them",
        arguments: [Float(-0.0), 1.1, .infinity, .leastNonzeroMagnitude])
    func floats(value: Float) throws {
        var message = MessageWriter()
        message.write(value)
        var reader = MessageReader(message.bytes)
        #expect(try reader.readFloat().bitPattern == value.bitPattern)
        #expect(reader.isAtEnd)
    }

    @Test("T5.1: a message without room starts over and says so")
    func overflow() throws {
        var generator = SeededGenerator(seed: 0x5101)
        var digest = CaptureDigest()
        var message = MessageWriter(capacity: 32)
        for _ in 0..<1000 {
            message.write(contentsOf: [UInt8](repeating: 0, count: generator.number(below: 33)))
            digest.add(message.bytes.count)
            digest.add(message.hasOverflowed)
            if generator.number(below: 10) == 0 { message.removeAll() }
        }
        #expect(digest.text == (try Self.rows("overflow")[0].result))
    }

    @Test("Something larger than the whole message is left out, where id's code stops the game")
    func tooLarge() {
        var message = MessageWriter(capacity: 4)
        message.write(UInt8(1))
        message.write(contentsOf: [1, 2, 3, 4, 5])
        #expect(message.bytes.isEmpty)
        #expect(message.hasOverflowed)
    }

    @Test("T5.1: the byte that guards a player's commands")
    func checksums() throws {
        var generator = SeededGenerator(seed: 0x5102)
        var digest = CaptureDigest()
        for _ in 0..<10_000 {
            let length = generator.number(below: 80)
            let sequence =
                generator.number(below: 3) != 0
                ? UInt32(generator.number(below: 5000)) : UInt32(generator.next() >> 33)
            let bytes = (0..<length).map { _ in UInt8(truncatingIfNeeded: generator.next()) }
            digest.add(Int(CommandChecksum.checksum(of: bytes, sequence: sequence)))
        }
        #expect(digest.text == (try Self.rows("checksums")[0].result))
    }

    @Test("T5.6: reading past the end is an error that names the message and the place")
    func truncated() {
        var reader = MessageReader([1, 2, 3], name: "server message")
        #expect(throws: Never.self) { try reader.readInteger(as: UInt8.self) }
        #expect(
            throws: MalformedDataError(
                file: "server message", section: "data", offset: 1, reason: .truncated(needed: 4, available: 2))
        ) { try reader.readInteger(as: Int32.self) }
        #expect(throws: MalformedDataError.self) { try reader.readText() }
    }
}
