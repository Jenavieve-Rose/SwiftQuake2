// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("The game's file system")
struct GameFileSystemTests {
    @Test("A written file comes before a loose one, and after the archives of its game")
    func writeFolderPrecedence() throws {
        var world = try World([
            "data/baseq2/a": "data", "write/baseq2/a": "written", "data/baseq2/b": "data", "data/mod/c": "data mod",
            "write/baseq2/c": "written base", "write/save": "not a game file",
        ])
        #expect(try world.text("a") == "written")
        #expect(try world.text("b") == "data")
        #expect(try world.text("c") == "written base")
        try world.run("set game mod")
        #expect(try world.text("c") == "data mod")

        var archive = PAKBuilder()
        archive.add("a", "archive")
        try world.folder.write(archive.bytes, to: "data/baseq2/pak0.pak")
        try world.run("set game baseq2")
        let restarted = try GameFileSystem(GameFolders(data: world.folder.location("data")))
        #expect(try restarted.file(named: "a")?.contents() == Array("archive".utf8))
        #expect(restarted.file(named: "a")?.isInArchive == true)
        #expect(restarted.file(named: "b")?.isInArchive == false)
        #expect(restarted.file(named: "a")?.byteCount == 7)
        #expect(restarted.file(named: "b")?.byteCount == 4)
    }

    @Test(
        "B-2.4: a name can't leave the game's folders",
        arguments: [
            "../../outside/secret", "../../../../../../../../etc/hosts", "..\\..\\outside\\secret",
            "maps/../../../outside/secret", "maps/..\\../../outside/secret", "../../data2/secret", "", ".", "..",
            "../..", "a\0b", "maps", "maps/", "x/",
        ])
    func escapingNames(name: String) throws {
        let world = try World([
            "outside/secret": "s", "data2/secret": "s", "data/baseq2/maps/x": "x", "data/baseq2/x": "x",
        ])
        #expect(world.files.file(named: name) == nil)
    }

    @Test("A name with two dots that stays inside works, and a backslash separates folders")
    func containedDots() throws {
        let world = try World(["data/baseq2/maps/x": "x", "data/mod/y": "y"])
        #expect(try world.text("models/../maps/x") == "x")
        #expect(try world.text("../mod/y") == "y")
        #expect(try world.text("maps\\x") == "x")
        #expect(try world.text("/maps/x") == "x")
    }

    @Test("B-2.5: with no game named, files are written to baseq2 again")
    func leavingAGame() throws {
        var world = try World(game: "mod")
        #expect(world.files.game == GameFolder("mod"))
        try world.run("set game \"\"")
        #expect(world.files.game == .base)
        #expect(world.files.game.folderName == "baseq2")
    }

    @Test("B-2.10: the data folder's path doesn't choose the game")
    func gameNamesInThePath() throws {
        let folder = try TemporaryFolder()
        try folder.write("x", to: "rogue/xatrix/baseq2/x")
        let files = try GameFileSystem(GameFolders(data: folder.location("rogue/xatrix")))
        #expect(files.game == .base)
        #expect(files.file(named: "x")?.byteCount == 1)
    }

    @Test(
        "B-2.8: a refused game leaves everything as it was",
        arguments: ["../x", "a/b", "C:", ".", "..", "a..b"])
    func refusedGame(name: String) throws {
        var world = try World(["data/mod/x": "x"], game: "mod")
        let printed = try world.run("set game \(name)")
        #expect(printed == "Gamedir should be a single filename, not a path\n")
        #expect(world.interpreter.variables["game"]?.text == "mod")
        #expect(world.interpreter.variables["game"]?.flags == [.latch, .serverInfo])
        #expect(world.interpreter.variables["gamedir"]?.text == "mod")
        #expect(try world.text("x") == "x")
    }

    @Test(
        "B-2.8: the name of a game's folder is never a path",
        arguments: ["..", ".", "a..b", "/", "a/b", "a\\b", "C:", "a\nb"])
    func gameFolderNames(name: String) {
        #expect(GameFolder(name) == nil)
    }

    @Test("B-2.8: a refused game on the command line starts the base game")
    func refusedGameAtStart() throws {
        let world = try World(game: "../x")
        #expect(world.files.game == .base)
        #expect(world.interpreter.variables["game"]?.text == "")
    }

    @Test("B-2.6: autoexec.cfg runs however long the folder's path is, and from the write folder too")
    func autoexec() throws {
        var world = try World([
            "data/mod/autoexec.cfg": "echo of the mod\n", "write/other/autoexec.cfg": "echo of the other",
        ])
        #expect(world.folder.url.path().utf8.count > 43)
        let restart = "[vid_restart][snd_restart]"
        #expect(try world.run("set game mod") == restart + "execing autoexec.cfg\nof the mod \n")
        #expect(try world.run("set game other") == restart + "execing autoexec.cfg\nof the other \n")
        #expect(try world.run("set game none") == restart)
    }

    @Test("A dedicated server has no video or sound to restart")
    func dedicated() throws {
        var world = try World()
        world.interpreter.variables.register("dedicated", default: "1", flags: .writeProtected)
        #expect(try world.run("set game mod") == "")
    }

    @Test("B-2.11: a stray file doesn't hide the folders after it")
    func strayFile() throws {
        let world = try World([
            "data/baseq2/players/a/x": "", "data/baseq2/players/b.txt": "", "data/baseq2/players/c/x": "",
        ])
        let listing = try #require(world.files.listings(matching: "players/*", kind: .folders)?.last)
        #expect(listing.names == ["a", "c"])
    }

    @Test("Names are gathered from archives and folders, each once")
    func names() throws {
        var archive = PAKBuilder()
        for name in ["maps/b.bsp", "maps/A.bsp", "maps/deep/x.bsp", "maps/c.txt", "mapsx.bsp"] { archive.add(name, "") }
        let folder = try TemporaryFolder()
        try folder.write(archive.bytes, to: "baseq2/pak0.pak")
        try folder.write("", to: "baseq2/maps/a.bsp")
        try folder.write("", to: "baseq2/maps/d.bsp")
        let files = try GameFileSystem(GameFolders(data: folder.url))
        #expect(files.names(matching: "maps/*.bsp") == ["maps/b.bsp", "maps/A.bsp", "maps/d.bsp"])
    }

    @Test("B-2.1: a damaged archive stops the start with a message that names it")
    func damagedArchive() throws {
        let folder = try TemporaryFolder()
        try folder.write("not an archive", to: "baseq2/pak1.pak")
        let path = folder.url.path(percentEncoded: false)
        #expect(throws: EngineError.fatal("\(path)baseq2/pak1.pak: header at byte 0: it is not a packfile")) {
            try GameFileSystem(GameFolders(data: folder.url))
        }
    }

    @Test("B-2.1: a damaged entry is named on the console, and the rest works")
    func damagedEntry() throws {
        var archive = PAKBuilder()
        archive.add("bad", "x")
        archive.add("good", "y")
        archive.entries[0].count = -5
        let folder = try TemporaryFolder()
        try folder.write(archive.bytes, to: "baseq2/pak0.pak")
        try folder.write("loose", to: "baseq2/bad")
        var files = try GameFileSystem(GameFolders(data: folder.url))
        #expect(files.takeOutput().contains("(2 files)\n"))
        #expect(try files.file(named: "good")?.contents() == [UInt8(ascii: "y")])
        #expect(try files.file(named: "bad")?.contents() == Array("loose".utf8))
    }

    @Test("basedir and cddir say where the data is")
    func folderVariables() throws {
        let folder = try TemporaryFolder()
        try folder.write("disc", to: "disc/baseq2/x")
        try folder.write("data", to: "hard/baseq2/y")
        var interpreter = CommandInterpreter<FileSystemCommand>()
        interpreter.append(
            "set basedir \(folder.location("hard").path())\nset cddir \(folder.location("disc").path())\n")
        while interpreter.nextAction() != nil {}
        let folders = try GameFolders(variables: &interpreter.variables, defaultData: folder.location("nowhere"))
        let files = try GameFileSystem(folders, interpreter: &interpreter)
        #expect(files.file(named: "x") != nil)
        #expect(files.file(named: "y") != nil)
        #expect(interpreter.variables["basedir"]?.flags == .writeProtected)
        #expect(interpreter.variables["cddir"]?.flags == .writeProtected)
    }

    @Test("Loose media are found by name and number, the current game's first")
    func media() throws {
        var world = try World([
            "data/baseq2/video/idlog.cin": "base", "data/baseq2/video/end.cin": "end",
            "data/mod/video/idlog.cin": "mod",
            "data/baseq2/music/02.ogg": "two", "data/baseq2/music/11.ogg": "eleven", "data/mod/music/02.ogg": "mod two",
            "data/baseq2/music/readme.txt": "", "data/baseq2/music/100.ogg": "",
        ])
        #expect(try world.files.cinematic(named: "idlog.cin")?.contents() == Array("base".utf8))
        #expect(try world.files.musicTrack(11)?.contents() == Array("eleven".utf8))
        #expect(world.files.musicTrack(3) == nil)
        #expect(world.files.musicTrack(-1) == nil)
        #expect(world.files.musicTracks == [2, 11])
        #expect(world.files.cinematicNames == ["end.cin", "idlog.cin"])
        try world.run("set game mod")
        #expect(try world.files.cinematic(named: "idlog.cin")?.contents() == Array("mod".utf8))
        #expect(try world.files.cinematic(named: "end.cin")?.contents() == Array("end".utf8))
        #expect(try world.files.musicTrack(2)?.contents() == Array("mod two".utf8))
        #expect(world.files.cinematic(named: "../../../outside/x.cin") == nil)
    }
}
