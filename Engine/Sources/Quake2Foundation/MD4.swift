// SPDX-License-Identifier: GPL-2.0-or-later
// id's qcommon/md4.c, which is RSA's reference code for RFC 1320.

/// The MD4 digest, with which a client proves that it has the server's map.
///
/// The words have 32 bits here. id's `unsigned long` has 64 on today's systems, which gives other digests (bug
/// B-0.9).
///
/// ```swift
/// let mapChecksum = MD4.checksum(of: bspFile)
/// ```
public enum MD4 {
    /// The size of the blocks that the digest works on, in bytes.
    private static let blockSize = 64

    /// One of the three passes over a block.
    private struct Round {
        /// Mixes three words of the digest.
        let mix: @Sendable (UInt32, UInt32, UInt32) -> UInt32

        /// The number added in each step.
        let constant: UInt32

        /// How far each of four steps in turn rotates.
        let shifts: [UInt32]

        /// The order in which the pass reads the block's 16 words.
        let order: [Int]
    }

    /// The three passes.
    private static let rounds = [
        Round(mix: { $0 & $1 | ~$0 & $2 }, constant: 0, shifts: [3, 7, 11, 19], order: Array(0..<16)),
        Round(
            mix: { $0 & $1 | $0 & $2 | $1 & $2 }, constant: 0x5A82_7999, shifts: [3, 5, 9, 13],
            order: [0, 4, 8, 12, 1, 5, 9, 13, 2, 6, 10, 14, 3, 7, 11, 15]),
        Round(
            mix: { $0 ^ $1 ^ $2 }, constant: 0x6ED9_EBA1, shifts: [3, 9, 11, 15],
            order: [0, 8, 4, 12, 2, 10, 6, 14, 1, 9, 5, 13, 3, 11, 7, 15]),
    ]

    /// Returns the four words of the digest combined into one (`Com_BlockChecksum`).
    ///
    /// - Parameter bytes: The bytes, such as a whole map file.
    /// - Returns: The checksum that the server sends with the name of its map.
    public static func checksum(of bytes: [UInt8]) -> UInt32 {
        let digest = digest(of: bytes)
        return digest.x ^ digest.y ^ digest.z ^ digest.w
    }

    /// Returns the digest of some bytes.
    ///
    /// - Parameter bytes: The bytes.
    /// - Returns: The digest's four words. RFC 1320 prints each from its low byte to its high one.
    public static func digest(of bytes: [UInt8]) -> SIMD4<UInt32> {
        var digest = SIMD4<UInt32>(0x6745_2301, 0xEFCD_AB89, 0x98BA_DCFE, 0x1032_5476)
        let wholeCount = bytes.count / blockSize * blockSize
        for start in stride(from: 0, to: wholeCount, by: blockSize) {
            add(bytes[start..<start + blockSize], to: &digest)
        }
        // The rest is followed by a 1 bit, zeros, and the length in bits.
        var end = ByteWriter()
        end.append(contentsOf: bytes[wholeCount...])
        end.append(UInt8(0x80))
        let zeros = (blockSize - (end.bytes.count + 8) % blockSize) % blockSize
        end.append(contentsOf: repeatElement(0, count: zeros))
        end.append(UInt64(bytes.count) * 8)
        for start in stride(from: 0, to: end.bytes.count, by: blockSize) {
            add(end.bytes[start..<start + blockSize], to: &digest)
        }
        return digest
    }

    /// Mixes one block into the digest (`MD4Transform`).
    ///
    /// - Parameters:
    ///   - block: The block's 64 bytes.
    ///   - digest: The digest so far.
    private static func add(_ block: ArraySlice<UInt8>, to digest: inout SIMD4<UInt32>) {
        let words = (0..<16).map { word in
            (0..<4).reduce(UInt32(0)) { $0 | UInt32(block[block.startIndex + word * 4 + $1]) << ($1 * 8) }
        }
        var state = digest
        for round in rounds {
            for (step, word) in round.order.enumerated() {
                // MD4 is defined on words that wrap around.
                let sum = state.x &+ round.mix(state.y, state.z, state.w) &+ words[word] &+ round.constant
                let shift = round.shifts[step % 4]
                state = SIMD4(state.w, sum << shift | sum >> (32 - shift), state.y, state.z)
            }
        }
        digest &+= state
    }
}
