// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Cinematics")
struct CinematicTests {
    /// A film of 4 by 2 pixels in the colours 0 and 1, each of which takes one bit.
    struct Film {
        /// The numbers of the header: the width, the height, the rate, the size of a sample and the channels.
        var header: [Int32] = [4, 2, 11_025, 1, 1]

        /// How often each pixel follows each other one.
        var counts: [UInt8] = {
            var counts = Array(repeating: UInt8(0), count: 65_536)
            for index in [0, 1, 256, 257] { counts[index] = 1 }
            return counts
        }()

        /// The frames.
        var frames = ByteBuilder()

        /// Adds a frame.
        ///
        /// - Parameters:
        ///   - command: The command, 1 if colours follow.
        ///   - colors: The colours.
        ///   - count: The number of pixels that the frame gives.
        ///   - packed: The packed pixels.
        ///   - size: The size that the frame gives, or `nil` for the right one.
        ///   - sound: The sound.
        mutating func add(
            command: Int32 = 0, colors: [UInt8] = [], count: Int32 = 8, _ packed: [UInt8], size: Int32? = nil,
            sound: [UInt8]
        ) {
            frames.append(command)
            frames.append(bytes: colors)
            frames.append(size ?? Int32(packed.count + 4))
            frames.append(count)
            frames.append(bytes: packed + sound)
        }

        /// The film as it is on the disk, with the command that ends it.
        var bytes: [UInt8] {
            var file = ByteBuilder()
            file.append(integers: header)
            file.append(bytes: counts + frames.bytes)
            file.append(Int32(2))
            return file.bytes
        }
    }

    /// Returns some samples.
    ///
    /// - Parameter count: The number of bytes.
    /// - Returns: The bytes, which are all 9.
    static func sound(_ count: Int) -> [UInt8] {
        Array(repeating: 9, count: count)
    }

    @Test("3.7: pixels, colours that change and sound at a rate that isn't a multiple of 14")
    func film() throws {
        var film = Film()
        film.add([0b0101_0011], sound: Self.sound(787))
        film.add(command: 1, colors: Array(repeating: 7, count: 768), [0b1000_0000], sound: Self.sound(788))
        film.add([0xFF], sound: Self.sound(787))
        var stream = try CINStream(film.bytes, name: "test.cin")
        #expect([stream.width, stream.height] == [4, 2] && stream.soundFormat?.rate == 11_025)
        let frames = try [stream.nextFrame(), stream.nextFrame(), stream.nextFrame()].compactMap(\.self)
        #expect(
            frames.map(\.pixels) == [[1, 1, 0, 0, 1, 0, 1, 0], [0, 0, 0, 0, 0, 0, 0, 1], [1, 1, 1, 1, 1, 1, 1, 1]])
        #expect(frames.map(\.palette[0].x) == [0, 7, 7])
        #expect(frames.map(\.sound.count) == [787, 788, 787])
        #expect(try stream.nextFrame() == nil && stream.frameCount == 3)
    }

    @Test("3.7: the trees join the rarest pixels first, and the lower number of two that are equal")
    func trees() throws {
        var film = Film()
        film.header = [5, 1, 0, 0, 0]
        for tree in 0..<256 {
            // Counts of 1, 1, 2 and 9: codes of three, three, two and one bits.
            for (pixel, count) in [(3, 1), (200, 1), (5, 2), (0, 9)] { film.counts[tree * 256 + pixel] = UInt8(count) }
            film.counts[tree * 256 + 1] = 0
        }
        // 3 and 200 join to a node of the count 2, which comes after the pixel 5 with the same count. The codes are
        // 0 0 for 5, 0 1 0 for 3, 0 1 1 for 200 and 1 for 0, and the first bit is the lowest.
        film.add(count: 5, [0b1100_0010, 0b11], sound: [])
        var stream = try CINStream(film.bytes, name: "")
        #expect(stream.soundFormat == nil)
        #expect(try stream.nextFrame()?.pixels == [3, 5, 200, 0, 0])
    }

    @Test("3.7: a pixel that only one other follows is followed by 0, as in id's code")
    func singleFollower() throws {
        var film = Film()
        film.counts[257] = 0
        film.counts[256] = 0
        film.counts[256 + 44] = 200
        film.header = [4, 2, 0, 0, 0]
        film.add([0b0000_0101], sound: [])
        var stream = try CINStream(film.bytes, name: "")
        #expect(try stream.nextFrame()?.pixels == [1, 0, 1, 0, 0, 0, 0, 0])
    }

    @Test("B-3.12: better sound than id's client had room for", arguments: [(44_100, 3150), (48_000, 3428)])
    func highRates(rate: Int32, sampleCount: Int) throws {
        var film = Film()
        film.header = [4, 2, rate, 2, 2]
        film.add([0], sound: Self.sound(sampleCount * 4))
        var stream = try CINStream(film.bytes, name: "")
        #expect(try stream.nextFrame()?.sound.count == sampleCount * 4)
    }

    @Test("B-3.5: a header that no film has")
    func damagedHeader() {
        let headers: [[Int32]] = [
            [0, 2, 0, 0, 0], [4, 0, 0, 0, 0], [-4, -2, 0, 0, 0], [1 << 20, 2, 0, 0, 0], [.max, .max, 0, 0, 0],
            [4, 2, -1, 1, 1], [4, 2, 48_001, 1, 1], [4, 2, 22_050, 0, 1], [4, 2, 22_050, 3, 1], [4, 2, 22_050, 2, 3],
        ]
        for header in headers {
            var film = Film()
            film.header = header
            #expect(throws: MalformedDataError.self, "\(header)") { try CINStream(film.bytes, name: "") }
        }
        #expect(throws: MalformedDataError.self) { try CINStream(Array(Film().bytes.prefix(60_000)), name: "") }
    }

    @Test("B-3.5: a damaged frame ends the film with an error")
    func damagedFrames() throws {
        var films = Array(repeating: Film(), count: 8)
        films[0].add(count: 7, [0], sound: Self.sound(787))
        films[1].add(count: -1, [0], sound: Self.sound(787))
        films[2].add([], sound: Self.sound(787))
        films[3].add([0], size: 3, sound: Self.sound(787))
        films[4].add([0], size: 0x2_0001, sound: Self.sound(0x2_1000))
        films[5].add([0], sound: Self.sound(700))
        films[6].add(command: 1, colors: [1, 2, 3], [0], sound: [])
        films[7].add(count: 9, [0, 0], sound: Self.sound(787))
        for (index, film) in films.enumerated() {
            var stream = try CINStream(film.bytes, name: "")
            #expect(throws: MalformedDataError.self, "\(index)") { try stream.nextFrame() }
            #expect(try stream.nextFrame() == nil)
        }
        // A film without its last command just ends.
        var stream = try CINStream(Array(Film().bytes.dropLast(2)), name: "")
        #expect(try stream.nextFrame() == nil)
    }
}
