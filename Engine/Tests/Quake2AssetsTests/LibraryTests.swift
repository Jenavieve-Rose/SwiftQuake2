// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Assets
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Finding assets by name")
struct LibraryTests {
    /// Makes a game with some files in an archive.
    ///
    /// - Parameters:
    ///   - folder: The folder for the game.
    ///   - files: The files by name.
    /// - Returns: The file system.
    /// - Throws: An error if the archive can't be written.
    private static func game(in folder: TemporaryFolder, _ files: [String: [UInt8]]) throws -> GameFileSystem {
        var archive = PAKBuilder()
        for (name, bytes) in files.sorted(by: { $0.key < $1.key }) {
            archive.add(name, String(latin1: bytes))
        }
        try folder.write(archive.bytes, to: "Game/baseq2/pak0.pak")
        return try GameFileSystem(GameFolders(data: folder.location("Game")))
    }

    @Test("3.8: the files behind short names, as Draw_FindPic and S_LoadSound find them")
    func names() {
        #expect(AssetName.picture("conchars") == "pics/conchars.pcx")
        #expect(AssetName.picture("/players/male/grunt_i.pcx") == "players/male/grunt_i.pcx")
        #expect(AssetName.picture("\\pics\\a.pcx") == "pics\\a.pcx")
        #expect(AssetName.texture("e1u1/floor1_1") == "textures/e1u1/floor1_1.wal")
        #expect(AssetName.sound("misc/udeath.wav") == "sound/misc/udeath.wav")
        #expect(AssetName.sound("#players/male/jump1.wav") == "players/male/jump1.wav")
        #expect(AssetName.sound("*jump1.wav") == nil)
    }

    @Test("3.8: the places of the font's characters, and a picture of another size (B-3.1)")
    func font() throws {
        #expect(ConsoleFont.place(of: UInt8(ascii: "A")) == [8, 32])
        #expect(ConsoleFont.place(of: 255) == [120, 120] && ConsoleFont.place(of: 0) == [0, 0])
        #expect(ConsoleFont.place(of: 32) == nil && ConsoleFont.place(of: 160) == nil)
        let small = try PCXImage(
            ImageTests.pcx(128, 64, (0..<64).flatMap { _ in [0xFF, 1, 0xFF, 1, 0xC2, 1] }), name: "")
        #expect(throws: MalformedDataError.self) { try ConsoleFont(small, name: "") }
    }

    @Test("3.8: the pictures of a number, cut at the width of its field")
    func numbers() {
        #expect(StatusNumber.normal.pictures(for: 100, width: 3) == ["num_1", "num_0", "num_0"])
        #expect(StatusNumber.alternate.pictures(for: -25, width: 3) == ["anum_minus", "anum_2", "anum_5"])
        #expect(StatusNumber.normal.pictures(for: 1234, width: 2) == ["num_1", "num_2"])
        #expect(StatusNumber.normal.pictures(for: 1_234_567, width: 9).count == 5)
        #expect(StatusNumber.normal.pictures(for: 1, width: 0).isEmpty)
        #expect(StatusNumber.normal.allPictures.count == 11 && StatusNumber.alternate.allPictures[10] == "anum_minus")
    }

    @Test("A3.3: a damaged or missing file is an answer, and many at once give the same as one by one")
    func loading() async throws {
        let folder = try TemporaryFolder()
        let picture = ImageTests.pcx(1, 1, [7])
        let files = try Self.game(in: folder, ["pics/a.pcx": picture, "pics/b.pcx": Array(picture.prefix(9))])
        let library = AssetLibrary(files: files)
        let names = ["a", "b", "c"].map(AssetName.picture)
        let serial = await library.load(PCXImage.self, named: names, execution: .serial)
        #expect(await library.load(PCXImage.self, named: names, execution: .parallel) == serial)
        #expect(serial[0].asset?.pixels == [7] && serial[2] == .missing)
        guard case .refused(let message) = serial[1] else {
            Issue.record("the damaged picture was loaded")
            return
        }
        #expect(message.contains("pics/b.pcx"))
    }

    @Test("3.10: a census, a description and a copy")
    func inspector() async throws {
        let folder = try TemporaryFolder()
        let files = try Self.game(
            in: folder,
            [
                "pics/a.pcx": ImageTests.pcx(1, 1, [7]), "pics/b.pcx": [1, 2], "default.cfg": [65, 66],
                "models/a.md2": MD2Builder().bytes, "sprites/a.sp2": ModelTests.sprite(),
                "maps/a.bsp": BSPBuilder().bytes,
                "textures/a.wal": ImageTests.wal(), "sound/a.wav": SoundTests.wav(SoundTests.chunk("data", [1, 0])),
            ])
        let inspector = AssetInspector(files: files)
        let census = await inspector.census(execution: .parallel)
        #expect(await inspector.census(execution: .serial) == census)
        #expect(census.rows.map(\.kind) == [.map, .picture, .texture, .model, .sprite, .sound, nil])
        #expect(census.rows.map(\.fileCount) == [1, 2, 1, 1, 1, 1, 1])
        #expect(census.faults.count == 1 && census.text.contains("other\t1\t2"))
        #expect(inspector.description(of: "models/a.md2").hasSuffix("2 frames, 3 vertices, 1 triangles, 1 skins"))
        #expect(inspector.description(of: "sound/a.wav").hasSuffix("1 samples at 22050 Hz"))
        #expect(inspector.description(of: "pics/b.pcx") == census.faults[0])
        #expect(inspector.description(of: "pics/c.pcx") == "pics/c.pcx: there is no such file")

        let output = folder.location("Copy")
        let location = try WritableLocation(output, dataFolders: [folder.location("Game")])
        #expect(try inspector.extract(startingWith: "pics/", to: location) == ["pics/a.pcx", "pics/b.pcx"])
        #expect(try Data(contentsOf: folder.location("Copy/baseq2/pics/b.pcx")) == Data([1, 2]))
    }

    @Test("3.10, B-2.3: an archive can't make the tool write outside its folder")
    func unsafeNames() throws {
        let folder = try TemporaryFolder()
        let files = try Self.game(in: folder, ["../../evil.cfg": [65], "a.cfg": [66]])
        let location = try WritableLocation(folder.location("Copy"), dataFolders: [folder.location("Game")])
        #expect(throws: (any Error).self) {
            try AssetInspector(files: files).extract(startingWith: "", to: location)
        }
        #expect(folder.files.filter { $0.hasSuffix(".cfg") }.isEmpty)
    }

    @Test(
        "3.8: the retail font and the digits of the status bar", .tags(.retailData),
        .enabled(if: RetailData.isAvailable))
    func retailPictures() async throws {
        let library = AssetLibrary(files: try RetailAssets().fileSystem(for: "baseq2"))
        let picture = try #require(library.load(PCXImage.self, named: ConsoleFont.fileName).asset)
        _ = try ConsoleFont(picture, name: ConsoleFont.fileName)
        let names = StatusNumber.allCases.flatMap(\.allPictures).map(AssetName.picture)
        let digits = await library.load(PCXImage.self, named: names, execution: .parallel)
        #expect(digits.count == 22 && digits.allSatisfy { $0.asset?.height == 24 && $0.asset?.width == 16 })
    }
}
