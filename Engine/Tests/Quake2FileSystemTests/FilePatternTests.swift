// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2FileSystem
import Testing

@Suite("File patterns")
struct FilePatternTests {
    @Test("Letters match in either case, as on Windows", arguments: [("*.PCX", "Skin.pcx"), ("[A-C]x", "bX")])
    func ignoresCase(pattern: String, name: String) {
        #expect(FilePattern(pattern).matches(name))
    }

    @Test(
        "A pattern that ends inside an escape or a set matches nothing",
        arguments: ["a\\", "*\\", "[\\", "[a-", "[a\\"])
    func unfinished(pattern: String) {
        #expect(!FilePattern(pattern).matches("a"))
        #expect(!FilePattern(pattern).matches(""))
    }

    @Test("Many stars take no longer than few", .timeLimit(.minutes(1)))
    func manyStars() {
        let pattern = FilePattern(String(repeating: "*a", count: 60) + "b")
        #expect(!pattern.matches(String(repeating: "a", count: 250)))
    }
}
