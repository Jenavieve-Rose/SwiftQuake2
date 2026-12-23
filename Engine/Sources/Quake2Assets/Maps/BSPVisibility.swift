// SPDX-License-Identifier: GPL-2.0-or-later
// dvis_t of id's qcommon/qfiles.h, and CM_DecompressVis of qcommon/cmodel.c.
import Quake2Foundation

/// What can be seen and heard from each cluster of a map (`dvis_t`).
///
/// ```swift
/// if map.visibility?.isVisible(cluster: 12, from: 3, by: .sight) == true { draw() }
/// ```
public struct BSPVisibility: Sendable, Hashable {
    /// The sense that a row is for, with the position that id's files give it.
    public enum Sense: Int, CaseIterable, Sendable {
        /// What can be seen (`DVIS_PVS`).
        case sight = 0

        /// What can be heard: all that can be seen from anything that can be seen (`DVIS_PHS`).
        case hearing = 1
    }

    /// The number of clusters.
    public let clusterCount: Int

    /// The places in ``bytes`` of each cluster's two rows, sight before hearing.
    private let offsets: [Int]

    /// The whole lump.
    ///
    /// Its rows are compressed: a zero is followed by the number of zeros it stands for.
    private let bytes: [UInt8]

    /// Reads the visibility lump.
    ///
    /// - Parameter reader: A reader at the start of the lump, which isn't empty.
    /// - Throws: `MalformedDataError` if there are fewer places than clusters, or a row that the lump doesn't hold.
    init(_ reader: BinaryReader) throws(MalformedDataError) {
        var reader = reader
        let start = reader
        let count = Int(try reader.readInteger(as: Int32.self))
        guard count >= 0, count <= reader.remainingCount / 8 else {
            throw reader.malformed("there is no room for \(count) clusters")
        }
        clusterCount = count
        var offsets: [Int] = []
        offsets.reserveCapacity(count * 2)
        for _ in 0..<count * 2 { offsets.append(Int(try reader.readInteger(as: Int32.self))) }
        self.offsets = offsets
        var whole = start
        bytes = Array(try whole.readBytes(whole.remainingCount))
        for offset in Set(offsets) where !hasWholeRow(at: offset) {
            throw reader.malformed("the row at \(offset) doesn't lie within the lump")
        }
    }

    /// The size of the compressed lump in bytes.
    public var byteCount: Int {
        bytes.count
    }

    /// The number of bytes in a row: one bit for each cluster.
    public var rowSize: Int {
        (clusterCount + 7) / 8
    }

    /// Returns the clusters that can be seen or heard from a cluster (`CM_ClusterPVS`, `CM_ClusterPHS`).
    ///
    /// - Parameters:
    ///   - cluster: The cluster, less than ``clusterCount``.
    ///   - sense: Sight or hearing.
    /// - Returns: One bit for each cluster, the lowest bit of the first byte for cluster 0.
    public func row(for cluster: Int, by sense: Sense) -> [UInt8] {
        var row: [UInt8] = []
        row.reserveCapacity(rowSize)
        var position = offsets[cluster * 2 + sense.rawValue]
        while row.count < rowSize {
            if bytes[position] != 0 {
                row.append(bytes[position])
                position += 1
            } else {
                // Zeros past the row's end are left out, as in id's code.
                let count = min(Int(bytes[position + 1]), rowSize - row.count)
                row.append(contentsOf: repeatElement(0, count: count))
                position += 2
            }
        }
        return row
    }

    /// Returns whether a cluster can be seen or heard from another.
    ///
    /// - Parameters:
    ///   - cluster: The cluster to look for.
    ///   - origin: The cluster to look from.
    ///   - sense: Sight or hearing.
    /// - Returns: `true` if it can.
    /// - Complexity: O(*n*), where *n* is the number of clusters. Keep the row to ask more than once.
    public func isVisible(cluster: Int, from origin: Int, by sense: Sense) -> Bool {
        row(for: origin, by: sense)[cluster / 8] & (1 << (cluster % 8)) != 0
    }

    /// Returns whether a row ends before the lump does.
    ///
    /// - Parameter offset: Where the row starts.
    /// - Returns: `true` if all of it is there.
    private func hasWholeRow(at offset: Int) -> Bool {
        guard offset >= 0 else { return false }
        var position = offset
        var count = 0
        while count < rowSize {
            guard position < bytes.count else { return false }
            if bytes[position] != 0 {
                count += 1
                position += 1
            } else {
                guard position + 1 < bytes.count else { return false }
                count += Int(bytes[position + 1])
                position += 2
            }
        }
        return true
    }
}
