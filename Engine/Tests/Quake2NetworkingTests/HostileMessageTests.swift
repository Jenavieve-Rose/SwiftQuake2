// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@Suite("Messages that no server of id's sends")
struct HostileMessageTests {
    /// Takes a packet apart as if it came from a server of today.
    ///
    /// - Parameter bytes: The packet.
    /// - Returns: The messages in it.
    /// - Throws: `MalformedDataError` if something in it isn't allowed.
    private static func decode(_ bytes: [UInt8]) throws(MalformedDataError) -> [ServerMessage] {
        var decoder = ServerMessageDecoder(accepting: .live)
        return try decoder.decode(bytes)
    }

    /// The bytes of a frame up to its entities, with the number 1.
    ///
    /// - Parameters:
    ///   - base: The frame that it is described from.
    ///   - areas: How many bytes of areas it has.
    /// - Returns: The bytes, which end with the kind of the entities.
    private static func frame(from base: UInt8, areas: UInt8 = 1) -> [UInt8] {
        [20, 1, 0, 0, 0, base, 0, 0, 0, 0, areas] + [UInt8](repeating: 255, count: Int(areas))
            + [17, 0, 0x10, 5, 0, 0, 0, 0, 18]
    }

    @Test(
        "T5.6, B-5.4, A5.2: a number beyond its limit is refused, and so is the whole message",
        arguments: [
            ("no message 0", [0]), ("no message 21", [21]), ("no message 255", [255]),
            ("a player outside a frame", [17, 0, 0]), ("entities outside a frame", [18, 0, 0]),
            ("changes of entities", [19]), ("a text without an end", [4, 65, 66]),
            ("the flash of the world", [1, 0, 0, 5]), ("the flash of entity 1,024", [1, 0, 4, 5]),
            ("the flash of a negative entity", [2, 255, 255, 5]), ("monster flash 211", [2, 1, 0, 211]),
            ("temporary entity 31", [3, 31]), ("temporary entity 32", [3, 32]), ("temporary entity 56", [3, 56]),
            ("direction 162", [3, 1, 0, 0, 0, 0, 0, 0, 162]),
            ("a beam from entity 1,024", [3, 16, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
            ("a sound of entity 1,024", [9, 8, 1, 0, 32]), ("a sound of a negative entity", [9, 8, 1, 0, 128]),
            ("text 2,080", [13, 32, 8, 65, 0]), ("a negative text", [13, 255, 255, 65, 0]),
            ("the baseline of entity 1,024", [14, 128, 1, 0, 4]),
            ("the baseline of a negative entity", [14, 128, 1, 255, 255]),
            ("a removed baseline", [14, 64, 5]),
            ("a file of -2 bytes", [16, 254, 255, 0]), ("a file that is cut off", [16, 9, 0, 50, 1, 2]),
            ("protocol 33", [12, 33, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0]),
            ("player 256", [12, 34, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0]),
            ("33 bytes of areas", frame(from: 0, areas: 33) + [0, 0]),
            ("a frame without a player", [20, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 18]),
            ("a way to move that is none", [20, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 17, 1, 0, 5, 0, 0, 0, 0, 18, 0, 0]),
            ("entity 1,024 in a frame", frame(from: 0) + [128, 1, 0, 4, 0, 0]),
            ("a negative entity in a frame", frame(from: 0) + [128, 1, 254, 255, 0, 0]),
            ("something gone from a whole frame", frame(from: 0) + [64, 5, 0, 0]),
            ("entities out of order", frame(from: 1) + [1, 6, 0, 0, 1, 5, 0, 0, 0, 0]),
            ("an entity that comes twice", frame(from: 1) + [1, 6, 0, 0, 1, 6, 0, 0, 0, 0]),
            ("entities without an end", frame(from: 0) + [1, 6, 0, 0]),
        ] as [(String, [UInt8])])
    func refused(what: String, bytes: [UInt8]) {
        // What came first in the packet doesn't act either: nothing at all is returned.
        #expect(throws: MalformedDataError.self, "\(what)") { try Self.decode([6] + bytes) }
    }

    @Test("The same frame without the fault is taken")
    func sound() throws {
        let messages = try Self.decode(Self.frame(from: 1) + [1, 5, 0, 0, 1, 6, 0, 0, 64, 7, 0, 0])
        guard case .frame(let frame) = messages.first else {
            Issue.record("no frame")
            return
        }
        #expect(frame.entities.count == 3)
        #expect(frame.areas == [255])
        #expect(frame.player.values.gunModel.rawValue == 5)
        #expect(messages.count == 1)
    }

    @Test("A frame can have 32 bytes of areas, one bit for each of the 256")
    func allAreas() throws {
        #expect(try Self.decode(Self.frame(from: 0, areas: 32) + [0, 0]).count == 1)
    }

    @Test("An error names the message and the byte")
    func description() {
        #expect(
            throws: MalformedDataError(
                file: "server message", section: "data", offset: 4, reason: .invalid("there is no monster flash 211"))
        ) { try Self.decode([2, 1, 0, 211]) }
    }

    @Test("Something that is gone but was never there is refused")
    func absent() throws {
        let old = EntityState(number: try #require(EntityNumber(5)))
        let change = EntityChange.removed(try #require(EntityNumber(6)))
        #expect(throws: MalformedDataError.self) {
            try EntityChange.apply([change], to: [old], baselines: EntityBaselines())
        }
        #expect(try EntityChange.apply([.removed(old.number)], to: [old], baselines: EntityBaselines()).isEmpty)
    }

    @Test(
        "T5.6: demos cut off or changed anywhere give errors, never a crash", .tags(.retailData),
        .enabled(if: RetailData.isAvailable), arguments: DemoFile.retail)
    func damaged(name: String, game: String, version: Int32) throws {
        var generator = SeededGenerator(seed: UInt64(version))
        var client = DemoClient()
        var refused = 0
        for packet in try DemoFile(named: name, of: game).messages.prefix(300) {
            for _ in 0..<8 {
                var damaged = packet
                if generator.number(below: 2) == 0 {
                    damaged.removeLast(generator.number(below: packet.count) + 1)
                } else {
                    for _ in 0...generator.number(below: 4) {
                        damaged[generator.number(below: packet.count)] = UInt8(truncatingIfNeeded: generator.next())
                    }
                }
                var victim = client
                do { _ = try victim.receive(damaged) } catch { refused += 1 }
            }
            _ = try client.receive(packet)
        }
        #expect(refused > 200)
    }
}
