// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@Suite("Messages of the retail demos", .tags(.retailData, .parity), .enabled(if: RetailData.isAvailable))
struct RetailDemoTests {
    @Test("T5.4: every value, frame and baseline is what id's client reads", arguments: DemoFile.retail)
    func decoded(name: String, game: String, version: Int32) throws {
        let rows = try Fixture(named: "reference-demos.tsv").rows.filter { $0[0] == game && $0[1] == name }
        let messages = try DemoFile(named: name, of: game).messages
        #expect(rows.count == (messages.count + 99) / 100)
        var client = DemoClient()
        for (block, row) in rows.enumerated() {
            var digest = CaptureDigest()
            var frames = 0
            var entities = 0
            let part = messages[(block * 100)..<min(block * 100 + 100, messages.count)]
            for packet in part {
                let last = client.frame?.number
                for message in try client.receive(packet) { digest.add(message) }
                digest.add(-1)
                if let frame = client.frame, frame.number != last {
                    digest.add(frame)
                    frames += 1
                    entities += frame.entities.count
                }
            }
            for index in 0..<MessageLimits.entityCount {
                if let number = EntityNumber(index) { digest.add(client.baselines[number]) }
            }
            #expect(client.data?.version.rawValue == version)
            let result = [String(version), String(block), String(part.count), String(frames), String(entities)]
            #expect(result + [digest.text] == Array(row[2...]), "\(game) \(name) \(block)")
        }
    }

    @Test("T5.5: the same messages come out when they are written again", arguments: DemoFile.retail)
    func encoded(name: String, game: String, version: Int32) throws {
        var decoder = ServerMessageDecoder(accepting: .recorded)
        for (index, packet) in try DemoFile(named: name, of: game).messages.enumerated() {
            var message = MessageWriter()
            for part in try decoder.decode(packet) { message.write(part, version: decoder.version) }
            #expect(message.bytes == packet, "\(game) \(name) \(index)")
        }
    }

    /// The demos of id's released server.
    ///
    /// Older ones had other rules for the old place of a player.
    private static let current = DemoFile.retail.filter { $0.version == ProtocolVersion.current.rawValue }

    @Test("T5.5: what the port finds changed between two frames is what the server sent", arguments: current)
    func changes(name: String, game: String, version: Int32) throws {
        var client = DemoClient()
        for packet in try DemoFile(named: name, of: game).messages {
            let old = client.frame
            for case .frame(let message) in try client.receive(packet) {
                guard let old, let new = client.frame, message.base == old.number else { continue }
                let changes = EntityChange.changes(
                    from: old.entities, to: new.entities, baselines: client.baselines, playerLimit: client.playerLimit)
                let result = try EntityChange.apply(changes, to: old.entities, baselines: client.baselines)
                #expect(result == new.entities)
                let sent = Dictionary(uniqueKeysWithValues: message.entities.map { ($0.number, $0) })
                for change in changes {
                    guard case .changed(let delta) = change, case .changed(let other) = sent[change.number] else {
                        #expect(change == sent[change.number])
                        continue
                    }
                    // A value that moved by less than a step was sent too, though it comes out unchanged.
                    #expect(delta.fields.isSubset(of: other.fields))
                }
            }
        }
    }
}
