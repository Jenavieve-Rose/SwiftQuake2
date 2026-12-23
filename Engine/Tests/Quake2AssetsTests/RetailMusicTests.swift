// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Assets
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite(
    "The retail music", .tags(.retailData, .parity, .long),
    .enabled(if: RetailData.isAvailable && FFmpeg.location != nil))
struct RetailMusicTests {
    #if DEBUG
        /// The number of seconds to compare.
        ///
        /// A build without optimisation is too slow for whole tracks.
        private static let duration: Int? = 15
    #else
        /// The number of seconds to compare, which is all of them.
        private static let duration: Int? = nil
    #endif

    /// Compares a track with what ffmpeg makes of it.
    ///
    /// - Parameter url: The track.
    /// - Returns: The number of samples that the track says it has, the number that ffmpeg found in the compared
    ///   part, and the largest difference.
    /// - Throws: An error if the track can't be read or ffmpeg fails.
    private static func compare(_ url: URL) throws -> (count: Int, expectedCount: Int, difference: Float) {
        var track = try VorbisStream([UInt8](Data(contentsOf: url)), name: url.lastPathComponent)
        let expected = try FFmpeg.samples(of: url, duration: duration)
        var difference: Float = 0
        var index = 0
        while index < expected.count, let block = track.nextBlock() {
            for sample in 0..<min(block[0].count, (expected.count - index) / 2) {
                difference = max(difference, abs(block[0][sample] - expected[index]))
                difference = max(difference, abs(block[1][sample] - expected[index + 1]))
                index += 2
            }
        }
        if index < expected.count { difference = .infinity }
        return (track.sampleCount, expected.count / 2, difference)
    }

    @Test("T3.7: the ten tracks of Quake II are within a step of 16 bits of ffmpeg's")
    func tracks() async throws {
        let data = try RetailData.installed.get()
        let urls = (2...11).map { data.url(of: "baseq2/music/\($0 < 10 ? "0" : "")\($0).ogg") }
        let results = await StageExecution.parallel.map(urls) { url in Result { try Self.compare(url) } }
        // The numbers of samples that ffprobe gives.
        let counts = [
            9_297_456, 6_160_476, 6_796_692, 7_650_468, 6_918_996, 9_576_756, 8_212_008, 6_963_684, 5_381_964,
            5_342_568,
        ]
        for (result, count) in zip(results, counts) {
            let comparison = try result.get()
            #expect(comparison.count == count)
            #expect(comparison.expectedCount == Self.duration.map { $0 * 44_100 } ?? count)
            #expect(comparison.difference < 1.0 / 32_768)
        }
    }
}

/// The program ffmpeg, if this Mac has it.
private enum FFmpeg {
    /// Where the program is, or `nil` if it isn't installed.
    static let location = ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"]
        .first { FileManager.default.isExecutableFile(atPath: $0) }

    /// Unpacks a file.
    ///
    /// - Parameters:
    ///   - url: The file.
    ///   - duration: The number of seconds to unpack, or `nil` for all.
    /// - Returns: The samples, with the channels side by side.
    /// - Throws: An error if the program can't be started, or if it fails.
    static func samples(of url: URL, duration: Int?) throws -> [Float] {
        let process = Process()
        process.executableURL = try URL(filePath: #require(location))
        let limit = duration.map { ["-t", String($0)] } ?? []
        process.arguments = ["-v", "error", "-i", url.path] + limit + ["-f", "f32le", "-"]
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        let data = try output.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        try #require(process.terminationStatus == 0)
        var reader = BinaryReader([UInt8](data), file: "ffmpeg")
        var samples: [Float] = []
        samples.reserveCapacity(data.count / 4)
        while reader.remainingCount >= 4 { samples.append(try reader.readFloat()) }
        return samples
    }
}
