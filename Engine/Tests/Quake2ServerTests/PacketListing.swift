// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2TestSupport
import Synchronization

/// A file with every packet of a scripted run, to find the first that differs from the reference's.
///
/// ```swift
/// PacketListing.shared?.add(packet, label: "base1/0/12")
/// ```
final class PacketListing: Sendable {
    /// The listing, or `nil` unless `SWIFTQUAKE2_EACH` is in the environment.
    static let shared = ProcessInfo.processInfo.environment["SWIFTQUAKE2_EACH"] == nil ? nil : PacketListing()

    /// The lines of the run so far.
    private let lines = Mutex("")

    /// Adds a packet.
    ///
    /// - Parameters:
    ///   - packet: The packet.
    ///   - label: The map, the client and the server's frame.
    func add(_ packet: [UInt8], label: String) {
        lines.withLock { $0 += "\(label)\t\(packet.hexadecimal)\n" }
    }

    /// Adds lines as they are.
    ///
    /// - Parameter text: The lines, each with its end.
    func add(lines text: String) {
        lines.withLock { $0 += text }
    }

    /// Adds a step.
    ///
    /// - Parameters:
    ///   - step: The step.
    ///   - map: The run's map.
    ///   - generator: The clients' random numbers, of which the next is written.
    func add(step: Int, of map: String, generator: SeededGenerator) {
        var generator = generator
        let next = String(generator.next(), radix: 16)
        let zeros = String(repeating: "0", count: 16 - next.count)
        lines.withLock { $0 += "\(map)/step/\(step)\t\(zeros)\(next)\n" }
    }

    /// Writes the lines to the file of a run.
    ///
    /// - Parameters:
    ///   - map: The run's map.
    ///   - players: How many players it has.
    func flush(to map: String, players: Int) {
        let text = lines.withLock { lines in
            defer { lines = "" }
            return lines
        }
        let file = URL.temporaryDirectory.appending(path: "swiftquake2-packets-\(map)-\(players).tsv")
        try? Data(text.utf8).write(to: file)
    }
}
