// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("The commands link and dir")
struct FileSystemCommandTests {
    @Test(
        "B-2.4: a link out of the game's folders is refused",
        arguments: ["/etc/", "../", "../outside/", "..", "a/../../outside/", "C:\\\\x", "/", "\\\\etc"])
    func escapingLinks(target: String) throws {
        var world = try World(["outside/secret": "s"])
        let printed = try world.run("link x \"\(target)\"")
        #expect(printed == "link: \(target) is outside the game's folders\n")
        #expect(try world.run("path").hasSuffix("Links:\n"))
    }

    @Test("B-2.4: a name can't leave the game's folders through a link")
    func escapingThroughLink() throws {
        var world = try World(["outside/secret": "s", "data/other/x": "linked"])
        try world.run("link maps/ other/")
        #expect(try world.text("maps/x") == "linked")
        #expect(try world.text("maps/../../outside/secret") == nil)
        #expect(try world.text("maps/") == nil)
    }

    @Test("A link may give a whole path inside the data or the write folder")
    func absoluteLinks() throws {
        var world = try World(["data/other/x": "data", "write/other/x": "written"])
        try world.run("link a \(world.folder.location("data/other/x").path(percentEncoded: false))")
        try world.run("link b \(world.folder.location("write/other/x").path(percentEncoded: false))")
        #expect(try world.text("a") == "data")
        #expect(try world.text("b") == "written")
    }

    @Test("B-2.7: removing a link that doesn't exist makes none")
    func removingNoLink() throws {
        var world = try World(["data/baseq2/x": "x"])
        try world.run("link x \"\"")
        #expect(try world.text("x") == "x")
        #expect(try world.run("path").hasSuffix("Links:\n"))
    }

    @Test("B-2.9: dir lists each folder once, the first searched first")
    func dir() throws {
        var world = try World(["data/baseq2/b.txt": "", "data/baseq2/a.pcx": "", "write/baseq2/c.txt": ""])
        let root = world.folder.url.path(percentEncoded: false)
        #expect(
            try world.run("dir") == """
                Directory of \(root)write/baseq2/*.*
                ----
                c.txt

                Directory of \(root)data/baseq2/*.*
                ----
                a.pcx
                b.txt


                """)
        #expect(try world.run("dir *.pcx").contains("----\na.pcx\n\n"))
    }

    @Test(
        "B-2.4: dir lists nothing outside the game's folders",
        arguments: ["../../*", "../../outside/*", "..\\\\..\\\\*", "x/../../../*"])
    func escapingDir(pattern: String) throws {
        var world = try World(["outside/secret": "s"])
        #expect(try world.run("dir \"\(pattern)\"") == "dir: only the game's folders can be listed\n")
    }

    @Test("B-2.4: dir takes a pattern of any length")
    func longDir() throws {
        var world = try World()
        let printed = try world.run(
            "dir " + String(repeating: "x", count: 100) + "/" + String(repeating: "y", count: 26))
        #expect(printed.contains("----\n\n"))
    }
}
