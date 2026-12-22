// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2TestSupport
import Testing

@Suite("Reference checksums")
struct ReferenceChecksumTests {
    @Test("id's CRC and MD4 give the published answers for 123456789", .tags(.parity))
    func publishedAnswers() throws {
        let capture = try Fixture(named: "reference-checksums.tsv")
        #expect(capture.rows.first == ["text", "9", "29b1", "a8c34a78"])
        #expect(capture.rows.count == 65)
    }

    @Test("SeededGenerator makes the blocks that the reference used", .tags(.parity))
    func blockLengths() throws {
        let capture = try Fixture(named: "reference-checksums.tsv")
        for row in capture.rows.dropFirst() {
            let seed = try #require(UInt64(row[0]))
            var generator = SeededGenerator(seed: seed)
            #expect(row[1] == String(generator.next() % 1024), "seed \(seed)")
        }
    }
}
