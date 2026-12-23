// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Collision
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@Suite("Delta coding", .tags(.parity))
struct DeltaTests {
    /// Compares ten rows of the capture with what the port writes and reads, 1,000 changes in each.
    ///
    /// - Parameters:
    ///   - kind: What the first column says.
    ///   - seed: The seed of the first row.
    ///   - item: Makes one change with the generator, adds what was read from it, and gives what was written.
    /// - Throws: What `item` throws, or an error if the capture can't be read.
    private static func compare(
        _ kind: String, seed: Int, item: (inout SeededGenerator, inout CaptureDigest) throws -> [UInt8]
    ) throws {
        let rows = try Fixture(named: "reference-deltas.tsv").rows.filter { $0[0] == kind }
        #expect(rows.count == 10)
        for (block, row) in rows.enumerated() {
            var generator = SeededGenerator(seed: UInt64(seed + block))
            var digest = CaptureDigest()
            var count = 0
            for _ in 0..<1000 {
                let bytes = try item(&generator, &digest)
                count += bytes.count
            }
            #expect([String(count), digest.text] == Array(row[2...]), "\(kind) \(block)")
        }
    }

    @Test("T5.2: 10,000 changes of an entity, byte for byte both ways")
    func entities() throws {
        try Self.compare("entity", seed: 0x5200) { generator, digest in
            var old = generator.entity()
            var new = old
            generator.change(&new)
            if generator.number(below: 8) == 0 { new = old }
            let number = try #require(EntityNumber(generator.number(below: MessageLimits.entityCount - 1) + 1))
            old.number = number
            new.number = number
            let isForced = generator.number(below: 2) != 0
            let isNew = generator.number(below: 4) == 0
            var message = MessageWriter()
            EntityDelta(from: old, to: new, isNew: isNew, isForced: isForced)?.write(to: &message)
            if !message.bytes.isEmpty {
                var reader = MessageReader(message.bytes)
                guard case .changed(let delta) = try reader.readEntityChange() else {
                    Issue.record("no change")
                    return []
                }
                #expect(reader.isAtEnd)
                digest.add(delta.applied(to: old))
            }
            digest.add(message.bytes.count)
            digest.add(message.bytes)
            return message.bytes
        }
    }

    @Test("T5.2, B-5.1, B-5.2: 10,000 changes of a player, byte for byte both ways")
    func players() throws {
        try Self.compare("player", seed: 0x5210) { generator, digest in
            let old = generator.player()
            var new = old
            generator.change(&new)
            let base = generator.number(below: 16) == 0 ? PlayerState() : old
            var message = MessageWriter()
            message.write(ServerMessage.Kind.playerInfo.rawValue)
            PlayerDelta(from: base, to: new).write(to: &message)
            var reader = MessageReader(message.bytes)
            _ = try reader.readInteger(as: UInt8.self)
            digest.add(try reader.readPlayerDelta().applied(to: base))
            #expect(reader.isAtEnd)
            digest.add(message.bytes.count)
            digest.add(message.bytes)
            return message.bytes
        }
    }

    @Test("T5.2: 10,000 changes of a command, byte for byte both ways")
    func commands() throws {
        try Self.compare("command", seed: 0x5220) { generator, digest in
            let old = generator.command()
            var new = generator.command()
            let choice = generator.choice()
            if choice & 1 == 0 { new.angles.x = old.angles.x }
            if choice & 2 == 0 { new.angles.y = old.angles.y }
            if choice & 4 == 0 { new.angles.z = old.angles.z }
            if choice & 8 == 0 { new.forward = old.forward }
            if choice & 16 == 0 { new.side = old.side }
            if choice & 32 == 0 { new.up = old.up }
            if choice & 64 == 0 { new.buttons = old.buttons }
            if choice & 128 == 0 { new.impulse = old.impulse }
            var message = MessageWriter()
            message.write(new, changedFrom: old)
            var reader = MessageReader(message.bytes)
            digest.add(try reader.readCommand(changedFrom: old))
            #expect(reader.isAtEnd)
            digest.add(message.bytes.count)
            digest.add(message.bytes)
            return message.bytes
        }
    }

    @Test(
        "B-5.1: a kick beyond the range of a byte becomes the strongest that fits",
        arguments: [(-40, -32), (40, 31.75), (-32, -32), (31.75, 31.75), (-7.9, -7.75)] as [(Float, Float)])
    func kick(degrees: Float, sent: Float) throws {
        var state = PlayerState()
        state.kickAngles.x = degrees
        #expect(try Self.received(state, after: PlayerState()).kickAngles.x == sent)
    }

    @Test("B-5.2: the gun's sway is sent although its frame stays")
    func gunSway() throws {
        var old = PlayerState()
        old.gunFrame = 9
        var new = old
        new.gunAngles.y = 1.5
        #expect(PlayerDelta(from: old, to: new).fields.contains(.weaponFrame))
        #expect(try Self.received(new, after: old).gunAngles.y == 1.5)
        #expect(!PlayerDelta(from: new, to: new).fields.contains(.weaponFrame))
    }

    @Test(
        "B-5.3: a skin from 32,768 to 65,535 keeps its number", arguments: [255, 256, 32_767, 40_000, 65_535, 65_536])
    func skins(number: UInt32) throws {
        let old = EntityState(number: try #require(EntityNumber(5)))
        var new = old
        new.skin = number
        var message = MessageWriter()
        EntityDelta(from: old, to: new)?.write(to: &message)
        var reader = MessageReader(message.bytes)
        guard case .changed(let delta) = try reader.readEntityChange() else {
            Issue.record("no change")
            return
        }
        #expect(delta.applied(to: old).skin == number)
    }

    @Test("B-5.5: an entity that hasn't changed isn't sent, whatever its number", arguments: [1, 255, 256, 1023])
    func unchangedEntity(index: Int) throws {
        let state = EntityState(number: try #require(EntityNumber(index)))
        #expect(EntityDelta(from: state, to: state) == nil)
        let forced = try #require(EntityDelta(from: state, to: state, isForced: true))
        var message = MessageWriter()
        forced.write(to: &message)
        #expect(message.bytes.count == (index > 255 ? 4 : 2))
        var reader = MessageReader(message.bytes)
        #expect(try reader.readEntityChange()?.number == state.number)
    }

    /// Returns what the other side makes of a player's change.
    ///
    /// - Parameters:
    ///   - new: The player now.
    ///   - old: The player before.
    /// - Returns: The player that was received.
    /// - Throws: `MalformedDataError` if the message can't be read.
    private static func received(_ new: PlayerState, after old: PlayerState) throws -> PlayerState {
        var message = MessageWriter()
        PlayerDelta(from: old, to: new).write(to: &message)
        var reader = MessageReader(message.bytes)
        return try reader.readPlayerDelta().applied(to: old)
    }
}
