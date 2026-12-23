// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Loading many files")
struct StagedLoadingTests {
    @Test("T2.5: com_parallel 0 and 1 give the same bytes in the same order")
    func sameBytes() async throws {
        let folder = try TemporaryFolder()
        var builder = PAKBuilder()
        for index in 0..<200 { builder.add("file\(index)", String(repeating: "\(index) ", count: index)) }
        try folder.write(builder.bytes, to: "baseq2/pak0.pak")
        try folder.write("loose", to: "baseq2/loose.txt")
        let files = try GameFileSystem(GameFolders(data: folder.url))
        let names = (0..<200).reversed().map { "file\($0)" } + ["missing", "loose.txt", "file7"]

        let serial = try await files.contents(of: names, execution: .serial)
        let parallel = try await files.contents(of: names, execution: .parallel)
        #expect(serial == parallel)
        #expect(serial.count == 203)
        #expect(serial[199] == [])
        #expect(serial[200] == nil)
        #expect(serial[201] == Array("loose".utf8))
        #expect(serial[202] == Array(String(repeating: "7 ", count: 7).utf8))
    }
}
