// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2TestSupport
import Testing

@Suite("Fixtures")
struct FixtureTests {
    @Test("Comments are left out, and columns are found by name")
    func table() throws {
        let fixture = try Fixture(text: "# made by a test\nname\tvalue\na\t1\nb\t\n")
        #expect(fixture.columns == ["name", "value"])
        #expect(fixture.rows == [["a", "1"], ["b", ""]])
        #expect(fixture.values(in: "value") == ["1", ""])
        #expect(fixture.values(in: "missing") == nil)
    }

    @Test("Text that isn't a table is rejected")
    func damaged() {
        #expect(throws: FixtureError.noColumns) { try Fixture(text: "# only a comment\n") }
        #expect(throws: FixtureError.unevenRow(2)) { try Fixture(text: "a\tb\n1\t2\n3\n") }
    }

    @Test("The reference server's capture of base1 is whole", .tags(.parity))
    func referenceServer() throws {
        let capture = try Fixture(named: "reference-server-base1.tsv")
        #expect(capture.columns == ["frame", "slots", "used", "entities", "game random", "server random"])
        #expect(capture.values(in: "frame") == (0..<100).map(String.init))
        // id's server draws one number when it starts and one in each frame.
        #expect(capture.values(in: "server random") == (2..<102).map(String.init))
        #expect(Set(try #require(capture.values(in: "entities"))).count == 100)
    }
}
