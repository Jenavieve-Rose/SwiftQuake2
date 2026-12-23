// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2FileSystem
import Quake2TestSupport
import Testing

@Suite("The write folder")
struct WritableLocationTests {
    /// A temporary folder with a data folder, `data`, and room for the write folder, `write`.
    let folder: TemporaryFolder

    /// The write folder.
    let location: WritableLocation

    /// The folder of a mod.
    let mod: GameFolder

    /// Makes the folders.
    ///
    /// - Throws: An error if they can't be made.
    init() throws {
        folder = try TemporaryFolder()
        try folder.write("retail", to: "data/baseq2/config.cfg")
        location = try WritableLocation(folder.location("write"), dataFolders: [folder.location("data")])
        mod = try #require(GameFolder("mod"))
    }

    @Test("Each kind of file has its place")
    func places() throws {
        try location.write([1], to: .configuration(in: .base))
        try location.write([2], to: .demo(named: "run", in: mod))
        try location.write([3], to: .screenshot(named: "quake00.png", in: .base))
        try location.write([4], to: .consoleText(named: "log", in: mod))
        try location.write([5], to: .save(named: "save1", file: "game.ssv", in: .base))
        try location.write([6], to: .download(named: "players/male/x.pcx", in: mod))
        try location.write([7], to: .download(named: "maps/deep/x.bsp", in: mod))
        #expect(
            folder.files.filter { $0.hasPrefix("write") } == [
                "write/baseq2/config.cfg", "write/baseq2/players/male/x.pcx", "write/baseq2/save/save1/game.ssv",
                "write/baseq2/scrnshot/quake00.png", "write/mod/demos/run.dm2", "write/mod/log.txt",
                "write/mod/maps/deep/x.bsp",
            ])
        #expect(try location.contents(of: .configuration(in: .base)) == [1])
        #expect(try location.contents(of: .configuration(in: mod)) == nil)
    }

    @Test("A file is replaced, added to, moved and removed")
    func operations() throws {
        let final = try WritablePath.download(named: "maps/x.bsp", in: .base)
        let partial = final.temporary
        #expect(partial.text == "baseq2/maps/x.tmp")
        try location.write([1, 2, 3], to: partial)
        try location.write([4], to: partial)
        try location.append([5, 6], to: partial)
        #expect(try location.contents(of: partial) == [4, 5, 6])
        try location.move(partial, to: final)
        #expect(try location.contents(of: partial) == nil)
        #expect(try location.contents(of: final) == [4, 5, 6])
        try location.remove(final)
        try location.remove(final)
        #expect(try location.contents(of: final) == nil)
        try location.append([9], to: final)
        #expect(try location.contents(of: final) == [9])
    }

    /// Names that must not be written: out of the folder, absolute, empty, or not one path everywhere.
    static let hostileNames = [
        "", ".", "..", "/", "/etc/x", "../x", "a/../../x", "a/../x", "a/..", "./x", "a//x", "a/", "..\\x", "a\\x",
        "C:x", "a\0b", "a\nb", "~/../x",
    ]

    @Test("T2.4: hostile names are refused for every kind of file (B-2.3)", arguments: hostileNames)
    func hostile(name: String) {
        let error = WriteError.unsafePath(name)
        #expect(throws: error) { try WritablePath.demo(named: name, in: .base) }
        #expect(throws: error) { try WritablePath.consoleText(named: name, in: .base) }
        #expect(throws: error) { try WritablePath.screenshot(named: name, in: .base) }
        #expect(throws: error) { try WritablePath.save(named: name, file: "game.ssv", in: .base) }
        #expect(throws: error) { try WritablePath.save(named: "save1", file: name, in: .base) }
        #expect(throws: (any Error).self) { try WritablePath.download(named: name, in: .base) }
        #expect(throws: (any Error).self) { try WritablePath.download(named: "maps/\(name)", in: .base) }
    }

    @Test("A save's folder and file are single names")
    func saveNames() {
        #expect(throws: WriteError.unsafePath("a/b")) { try WritablePath.save(named: "a/b", file: "x", in: .base) }
        #expect(throws: WriteError.unsafePath("a/b")) { try WritablePath.save(named: "x", file: "a/b", in: .base) }
    }

    @Test(
        "What id's client asks a server for may be downloaded",
        arguments: [
            "maps/x.bsp", "models/a/tris.md2", "models/a/skin.pcx", "sprites/s_x.sp2", "sprites/s_x.pcx",
            "players/a/tris.md2", "players/a/weapon.pcx", "players/a/death1.wav", "sound/a/b.wav", "pics/x.pcx",
            "env/unit1_rt.pcx", "env/unit1_rt.tga", "textures/e1u1/x.wal", "Maps/X.BSP",
        ])
    func downloads(name: String) throws {
        #expect(try WritablePath.download(named: name, in: .base).text == "baseq2/" + name)
    }

    @Test(
        "T2.4: nothing else may be downloaded (B-2.2)",
        arguments: [
            "pak3.pak", "maps/pak3.pak", "autoexec.cfg", "config.cfg", "maps/x.cfg", "gamex86.dll", "game.dylib",
            "players/x.dll", "x.bsp", "maps/x", "maps/.bsp", "maps/x.bsp.cfg", "save/save1/game.ssv", "video/x.cin",
            "sound/x.bsp", "maps.bsp", "maps/x.bsp/y",
        ])
    func refusedDownloads(name: String) {
        #expect(throws: WriteError.notDownloadable(name)) { try WritablePath.download(named: name, in: .base) }
    }

    @Test("T2.4: a symbolic link in the way is refused, and what it points at stays as it is")
    func symbolicLinks() throws {
        try folder.write("precious", to: "outside/config.cfg")
        try folder.link("write/baseq2", to: folder.location("outside"))
        try folder.link("write/mod/config.cfg", to: folder.location("outside/config.cfg"))
        try folder.link("write/mod/demos", to: folder.location("outside/new"))
        #expect(throws: (any Error).self) { try location.write([1], to: .configuration(in: .base)) }
        #expect(throws: (any Error).self) { try location.append([1], to: .configuration(in: .base)) }
        #expect(throws: (any Error).self) { try location.write([1], to: .configuration(in: mod)) }
        #expect(throws: (any Error).self) { try location.contents(of: .configuration(in: mod)) }
        #expect(throws: (any Error).self) { try location.write([1], to: .demo(named: "x", in: mod)) }
        #expect(throws: (any Error).self) { try location.remove(.configuration(in: .base)) }
        #expect(throws: (any Error).self) {
            try location.move(.configuration(in: .base), to: .demo(named: "y", in: .base))
        }
        #expect(try String(contentsOf: folder.location("outside/config.cfg"), encoding: .utf8) == "precious")
        // Not even a folder is made on the other side of a link.
        #expect(throws: (any Error).self) { try location.write([1], to: .demo(named: "x", in: .base)) }
        let outside = folder.location("outside").path(percentEncoded: false)
        #expect(try FileManager.default.subpathsOfDirectory(atPath: outside) == ["config.cfg"])
    }

    @Test(
        "A2.1: the write folder can't be the data folder, in it or around it",
        arguments: ["data", "data/baseq2", "data/new/folder", ".", "DATA", "alias", "alias/new"])
    func insideData(path: String) throws {
        try folder.link("alias", to: folder.location("data"))
        let before = folder.files
        #expect(throws: WriteError.insideGameData) {
            try WritableLocation(folder.location(path), dataFolders: [folder.location("data")])
        }
        #expect(folder.files == before)
        #expect(!FileManager.default.fileExists(atPath: folder.location("data/new").path(percentEncoded: false)))
    }

    @Test("A folder with a similar name isn't the data folder")
    func besideData() throws {
        _ = try WritableLocation(folder.location("data2"), dataFolders: [folder.location("data")])
    }
}
