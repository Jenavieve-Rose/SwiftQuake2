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

    /// The order in which the second pass reads a block's 16 words.
    private static let secondOrder = [0, 4, 8, 12, 1, 5, 9, 13, 2, 6, 10, 14, 3, 7, 11, 15]

    /// The order in which the third pass reads a block's 16 words.
    private static let thirdOrder = [0, 8, 4, 12, 2, 10, 6, 14, 1, 9, 5, 13, 3, 11, 7, 15]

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
            add(bytes.span.bytes.load(fromByteOffset: start, as: SIMD16<UInt32>.self), to: &digest)
        }
        // The rest is followed by a 1 bit, zeros, and the length in bits.
        var end = ByteWriter()
        end.append(contentsOf: bytes[wholeCount...])
        end.append(UInt8(0x80))
        let zeros = (blockSize - (end.bytes.count + 8) % blockSize) % blockSize
        end.append(contentsOf: repeatElement(0, count: zeros))
        end.append(UInt64(bytes.count) * 8)
        for start in stride(from: 0, to: end.bytes.count, by: blockSize) {
            add(end.bytes.span.bytes.load(fromByteOffset: start, as: SIMD16<UInt32>.self), to: &digest)
        }
        return digest
    }

    /// Mixes one block into the digest (`MD4Transform`).
    ///
    /// The steps are written out, since a map of two megabytes has a million and a half of them.
    ///
    /// - Parameters:
    ///   - words: The block, whose bytes stand in the order of the Mac's own integers.
    ///   - digest: The digest so far.
    private static func add(_ words: SIMD16<UInt32>, to digest: inout SIMD4<UInt32>) {
        var (first, second, third, fourth) = (digest.x, digest.y, digest.z, digest.w)
        // MD4 is defined on words that wrap around.
        for step in stride(from: 0, to: 16, by: 4) {
            first = (first &+ (second & third | ~second & fourth) &+ words[step]).rotated(by: 3)
            fourth = (fourth &+ (first & second | ~first & third) &+ words[step + 1]).rotated(by: 7)
            third = (third &+ (fourth & first | ~fourth & second) &+ words[step + 2]).rotated(by: 11)
            second = (second &+ (third & fourth | ~third & first) &+ words[step + 3]).rotated(by: 19)
        }
        for step in stride(from: 0, to: 16, by: 4) {
            let round =
                SIMD4(
                    words[secondOrder[step]], words[secondOrder[step + 1]], words[secondOrder[step + 2]],
                    words[secondOrder[step + 3]])
                &+ 0x5A82_7999
            first = (first &+ (second & third | second & fourth | third & fourth) &+ round[0]).rotated(by: 3)
            fourth = (fourth &+ (first & second | first & third | second & third) &+ round[1]).rotated(by: 5)
            third = (third &+ (fourth & first | fourth & second | first & second) &+ round[2]).rotated(by: 9)
            second = (second &+ (third & fourth | third & first | fourth & first) &+ round[3]).rotated(by: 13)
        }
        for step in stride(from: 0, to: 16, by: 4) {
            let round =
                SIMD4(
                    words[thirdOrder[step]], words[thirdOrder[step + 1]], words[thirdOrder[step + 2]],
                    words[thirdOrder[step + 3]])
                &+ 0x6ED9_EBA1
            first = (first &+ (second ^ third ^ fourth) &+ round[0]).rotated(by: 3)
            fourth = (fourth &+ (first ^ second ^ third) &+ round[1]).rotated(by: 9)
            third = (third &+ (fourth ^ first ^ second) &+ round[2]).rotated(by: 11)
            second = (second &+ (third ^ fourth ^ first) &+ round[3]).rotated(by: 15)
        }
        digest &+= SIMD4(first, second, third, fourth)
    }
}

extension UInt32 {
    /// Returns the word with its bits moved up, and those that fall out at the top put in at the bottom.
    ///
    /// - Parameter count: How far, from 1 to 31.
    /// - Returns: The rotated word.
    fileprivate func rotated(by count: UInt32) -> UInt32 {
        self << count | self >> (32 - count)
    }
}
