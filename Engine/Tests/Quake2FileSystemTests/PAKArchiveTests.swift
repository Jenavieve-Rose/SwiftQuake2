// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("PAK archives")
struct PAKArchiveTests {
    /// Opens the archive that a builder describes.
    ///
    /// - Parameter builder: The archive.
    /// - Returns: The archive as the port reads it.
    /// - Throws: `MalformedDataError` if it is refused.
    private func open(_ builder: PAKBuilder) throws -> PAKArchive {
        try PAKArchive(Data(builder.bytes), name: "test.pak")
    }

    /// Returns the error with which the port refuses some bytes.
    ///
    /// - Parameter bytes: The archive.
    /// - Returns: The error, or `nil` if the archive opens.
    private func refusal(of bytes: [UInt8]) -> MalformedDataError? {
        #expect(throws: MalformedDataError.self) { try PAKArchive(Data(bytes), name: "test.pak") }
    }

    /// Returns a file of an archive as text.
    ///
    /// - Parameters:
    ///   - name: The file's name.
    ///   - archive: The archive.
    /// - Returns: The text, or `nil` if there is no such file.
    private func text(_ name: String, in archive: PAKArchive) -> String? {
        archive.contents(of: name).map { String(latin1: $0) }
    }

    @Test("Files are found by name, whatever its case, and the first of two wins")
    func lookup() throws {
        var builder = PAKBuilder()
        builder.add("maps/Base1.bsp", "a map")
        builder.add("MAPS/BASE1.BSP", "another")
        builder.add("empty", "")
        let archive = try open(builder)
        #expect(text("maps/base1.bsp", in: archive) == "a map")
        #expect(text("empty", in: archive) == "")
        #expect(text("maps/base2.bsp", in: archive) == nil)
        #expect(text("maps\\base1.bsp", in: archive) == nil)
        #expect(archive.fileCount == 3)
        #expect(archive.names == ["maps/Base1.bsp", "MAPS/BASE1.BSP", "empty"])
        #expect(archive.faults.isEmpty)
    }

    @Test("An archive without files opens")
    func empty() throws {
        #expect(try open(PAKBuilder()).fileCount == 0)
    }

    @Test("T2.1: an archive that is cut short is refused with the place", arguments: [0, 3, 11, 12, 30, 80, 144])
    func truncated(count: Int) throws {
        var builder = PAKBuilder()
        builder.add("one", "12345")
        builder.add("two", "67890")
        #expect(builder.bytes.count == 150)
        let error = try #require(refusal(of: Array(builder.bytes.prefix(count))))
        #expect(error.file == "test.pak")
        #expect(error.section == (count < 12 ? "header" : "directory"))
    }

    @Test("T2.1: a file that isn't an archive is refused")
    func magic() throws {
        var builder = PAKBuilder()
        builder.magic = "PK\u{3}\u{4}"
        #expect(refusal(of: builder.bytes)?.reason == .invalid("it is not a packfile"))
    }

    @Test(
        "T2.1: a directory outside the file, or longer than id allows, is refused (B-2.1)",
        arguments: [(-1, nil), (1 << 30, nil), (nil, -1), (nil, -64), (nil, 1 << 30), (Int32.max, Int32.max)]
            as [(Int32?, Int32?)])
    func directory(offset: Int32?, length: Int32?) throws {
        var builder = PAKBuilder()
        builder.add("one", "12345")
        builder.directoryOffset = offset
        builder.directoryLength = length
        #expect(refusal(of: builder.bytes)?.section == "directory")
    }

    @Test("4,096 files are allowed, and one more is refused")
    func fileLimit() throws {
        var builder = PAKBuilder()
        for index in 0..<4096 { builder.add("file\(index)", "") }
        #expect(try open(builder).fileCount == 4096)
        builder.add("one more", "")
        #expect(refusal(of: builder.bytes)?.reason == .invalid("it has 4097 files, and 4096 are allowed"))
    }

    @Test("The rest after the last whole entry of a directory is ignored, even at the limit (B-2.1)")
    func unevenDirectory() throws {
        var builder = PAKBuilder()
        for index in 0..<4096 { builder.add("file\(index)", "") }
        builder.directoryLength = 4096 * 64 + 63
        #expect(try PAKArchive(Data(builder.bytes + [UInt8](repeating: 65, count: 63)), name: "x").fileCount == 4096)
    }

    @Test(
        "T2.1: an entry outside the file is left out, and the rest works (B-2.1)",
        arguments: [(-1, 5), (12, -1), (12, 1 << 20), (1 << 20, 0), (Int32.max, Int32.max), (Int32.min, Int32.min)])
    func badEntry(offset: Int32, count: Int32) throws {
        var builder = PAKBuilder()
        builder.add("bad", "12345")
        builder.add("good", "67890")
        builder.entries[0].offset = offset
        builder.entries[0].count = count
        let archive = try open(builder)
        #expect(text("bad", in: archive) == nil)
        #expect(text("good", in: archive) == "67890")
        #expect(archive.names == ["good"])
        let fault = try #require(archive.faults.first)
        #expect(archive.faults.count == 1)
        #expect(fault.offset == 22)
        #expect(fault.description.contains("bad"))
    }

    @Test("T2.1: entries may share bytes, with each other and with the directory")
    func overlapping() throws {
        var builder = PAKBuilder()
        builder.add("whole", "123456789")
        builder.entries.append(.init(name: "part", offset: 14, count: 4))
        builder.entries.append(.init(name: "directory", offset: 21, count: 5))
        let archive = try open(builder)
        #expect(text("part", in: archive) == "3456")
        #expect(text("directory", in: archive) == "whole")
    }

    @Test("T2.1: a name that fills its field ends there (B-2.1), and odd names are only names")
    func names() throws {
        let long = String(repeating: "n", count: 56)
        var builder = PAKBuilder()
        for name in [long, "", "/etc/hosts", "../../x", "caf\u{E9}", "name\0junk"] { builder.add(name, name + "!") }
        let archive = try open(builder)
        #expect(archive.names == [long, "", "/etc/hosts", "../../x", "caf\u{E9}", "name"])
        #expect(text(long, in: archive) == long + "!")
        #expect(text("../../x", in: archive) == "../../x!")
        #expect(text("CAF\u{E9}", in: archive) == "caf\u{E9}!")
    }

    @Test("Random damage gives an error or an archive, never a crash")
    func fuzz() throws {
        var builder = PAKBuilder()
        for index in 0..<8 { builder.add("file\(index)", "contents \(index)") }
        var generator = SeededGenerator(seed: 2)
        for _ in 0..<2000 {
            var bytes = builder.bytes
            for _ in 0..<Int.random(in: 1...6, using: &generator) {
                bytes[Int.random(in: 0..<bytes.count, using: &generator)] = .random(in: 0...255, using: &generator)
            }
            guard let archive = try? PAKArchive(Data(bytes), name: "fuzz") else { continue }
            #expect(archive.names.count + archive.faults.count == archive.fileCount)
            for name in archive.names { #expect(archive.contents(of: name) != nil) }
        }
    }
}
