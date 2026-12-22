// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2TestSupport
import Testing

/// A data folder of two small archives, made for one test and deleted after it.
///
/// ```swift
/// let folder = try SyntheticDataFolder()
/// #expect(throws: Never.self) { try RetailData.open(at: folder.url, expecting: folder.archives) }
/// ```
private final class SyntheticDataFolder {
    /// The folder, in the system's temporary folder.
    let url: URL

    /// What the archives hold when they are complete: the letters `abc`, and nothing.
    ///
    /// Their digests are the published SHA-256 examples for those inputs.
    let archives = [
        RetailArchive(
            path: "baseq2/pak0.pak", byteCount: 3,
            sha256: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
        RetailArchive(
            path: "baseq2/pak1.pak", byteCount: 0,
            sha256: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"),
    ]

    /// Creates the folder with both archives complete.
    ///
    /// - Throws: A Foundation error if the files can't be written.
    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "SwiftQuake2Tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: url.appending(path: "Game2/baseq2"), withIntermediateDirectories: true)
        try write("abc", to: "baseq2/pak0.pak")
        try write("", to: "baseq2/pak1.pak")
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    /// The data folder itself, named as the search expects.
    var data: URL { url.appending(path: "Game2", directoryHint: .isDirectory) }

    /// Replaces the contents of an archive.
    ///
    /// - Parameters:
    ///   - text: The new contents.
    ///   - path: The archive's path below the data folder.
    /// - Throws: A Foundation error if the file can't be written.
    func write(_ text: String, to path: String) throws {
        try Data(text.utf8).write(to: data.appending(path: path))
    }
}

@Suite("Retail data")
struct RetailDataTests {
    @Test("A complete folder opens")
    func complete() throws {
        let folder = try SyntheticDataFolder()
        let data = try RetailData.open(at: folder.data, expecting: folder.archives)
        #expect(data.archives == folder.archives)
        #expect(try Data(contentsOf: data.url(of: "baseq2/pak0.pak")) == Data("abc".utf8))
    }

    @Test("A folder that doesn't exist is reported")
    func missingFolder() throws {
        let folder = try SyntheticDataFolder()
        #expect(throws: RetailDataError.folderNotFound) {
            try RetailData.open(at: folder.url.appending(path: "Nowhere"), expecting: folder.archives)
        }
    }

    @Test("A missing archive is named")
    func missingArchive() throws {
        let folder = try SyntheticDataFolder()
        try FileManager.default.removeItem(at: folder.data.appending(path: "baseq2/pak1.pak"))
        #expect(throws: RetailDataError.archiveMissing("baseq2/pak1.pak")) {
            try RetailData.open(at: folder.data, expecting: folder.archives)
        }
    }

    @Test("A changed archive is rejected", arguments: ["abd", "ab", "abcd", ""])
    func changedArchive(contents: String) throws {
        let folder = try SyntheticDataFolder()
        try folder.write(contents, to: "baseq2/pak0.pak")
        #expect(throws: RetailDataError.archiveChanged("baseq2/pak0.pak")) {
            try RetailData.open(at: folder.data, expecting: folder.archives)
        }
    }

    @Test("The search goes up from the project, and the environment variable wins")
    func search() throws {
        let folder = try SyntheticDataFolder()
        let project = folder.url.appending(path: "SwiftQuake2/Engine/Tests/File.swift")
        let found = RetailData.locate(environment: [:], above: project)
        #expect(found?.standardizedFileURL.path() == folder.data.standardizedFileURL.path())

        let named = RetailData.locate(environment: ["SWIFTQUAKE2_DATA": "/elsewhere/data"], above: project)
        #expect(named?.path() == "/elsewhere/data/")
        #expect(RetailData.locate(environment: [:], above: URL(filePath: "/nowhere/File.swift")) == nil)
    }

    @Test("The data on this Mac, if there is any, is complete and unchanged")
    func installed() throws {
        switch RetailData.installed {
        case .success(let data): #expect(data.archives == RetailArchive.identified)
        case .failure(.folderNotFound): break
        case .failure(let error): Issue.record("The data folder can't be used: \(error)")
        }
    }

    @Test("Every identified archive opens as a PAK", .tags(.retailData), .enabled(if: RetailData.isAvailable))
    func magic() throws {
        let data = try RetailData.installed.get()
        for archive in data.archives {
            let handle = try FileHandle(forReadingFrom: data.url(of: archive.path))
            defer { try? handle.close() }
            #expect(try handle.read(upToCount: 4) == Data("PACK".utf8), "\(archive.path)")
        }
    }
}
