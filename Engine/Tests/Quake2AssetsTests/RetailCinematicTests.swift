// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Assets
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("The retail cinematics", .tags(.retailData, .parity, .long), .enabled(if: RetailData.isAvailable))
struct RetailCinematicTests {
    /// The number of frames that the capture's column `opening` covers.
    private static let openingFrameCount = 28

    /// Plays a film to its end, and compares it with a row of the reference's capture.
    ///
    /// A build without optimisation is far too slow for all 13,000 frames, so it stops after the opening.
    ///
    /// - Parameters:
    ///   - row: The row.
    ///   - bytes: The film.
    /// - Returns: The columns that differ, which should be none.
    /// - Throws: `MalformedDataError` if the film can't be played.
    private static func differences(from row: [String], of bytes: [UInt8]) throws(MalformedDataError) -> [String] {
        var film = try CINStream(bytes, name: row[1])
        guard let sound = film.soundFormat else { return ["no sound"] }
        let header = [film.width, film.height, sound.rate, sound.sampleSize, sound.channelCount]
        var differences = header.map { String($0) } == Array(row[2..<7]) ? [] : ["header"]
        var digest = AssetDigest()
        var sampleCount = 0
        while let frame = try film.nextFrame() {
            digest.add(frame.sound)
            digest.add(frame.palette.colors.flatMap { [$0.x, $0.y, $0.z] })
            digest.add(frame.pixels)
            sampleCount += frame.sound.count / sound.sampleSize / sound.channelCount
            guard film.frameCount == Self.openingFrameCount else { continue }
            if digest.text != row[9] { differences.append("opening") }
            #if DEBUG
                return differences
            #endif
        }
        if [film.frameCount, sampleCount].map({ String($0) }) != Array(row[7..<9]) { differences.append("length") }
        if digest.text != row[10] { differences.append("frames") }
        return differences
    }

    @Test("T3.6: every frame's pixels, colours and sound")
    func everyFrame() async throws {
        let rows = try Fixture(named: "reference-cinematics.tsv").rows
        #expect(rows.count == 26)
        let assets = try RetailAssets()
        // Films of 80 MB are read where they are used, so that only a few are in memory at a time.
        let films = try rows.map { row in
            (row: row, file: try #require(assets.fileSystem(for: row[0]).file(named: "video/\(row[1])")))
        }
        let results = await StageExecution.parallel.map(films) { film in
            Result { try Self.differences(from: film.row, of: film.file.contents()) }
        }
        for (result, row) in zip(results, rows) { #expect(try result.get() == [], "\(row[0]), \(row[1])") }
    }
}
