// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Checksums")
struct ChecksumTests {
    /// Returns the next bytes of a generator, one from each number.
    ///
    /// - Parameters:
    ///   - count: How many bytes.
    ///   - generator: The generator.
    /// - Returns: The bytes.
    private func bytes(_ count: Int, from generator: inout SeededGenerator) -> [UInt8] {
        (0..<count).map { _ in UInt8(truncatingIfNeeded: generator.next()) }
    }

    @Test("T1.6, B-0.9: the CRC and MD4 checksums of 65 blocks", .tags(.parity))
    func blocks() throws {
        for row in try Fixture(named: "reference-checksums.tsv").rows {
            var block = Array("123456789".utf8)
            if let seed = UInt64(row[0]) {
                var generator = SeededGenerator(seed: seed)
                let count = Int(generator.next() % 1024)
                block = bytes(count, from: &generator)
            }
            #expect(CRC16.checksum(of: block) == UInt16(row[2], radix: 16), "\(row[0])")
            #expect(MD4.checksum(of: block) == UInt32(row[3], radix: 16), "\(row[0])")
        }
    }

    @Test("T1.6: the check byte of 256 movement commands", .tags(.parity))
    func movementChecks() throws {
        let rows = try Fixture(named: "reference-movement-checks.tsv").rows
        #expect(rows.count == 256)
        for row in rows {
            var generator = SeededGenerator(seed: try #require(UInt64(row[0])))
            let count = Int(generator.next() % 81)
            let sequence = UInt32(generator.next() % 100_000)
            let block = bytes(count, from: &generator)
            #expect(MovementCheck.byte(for: block, sequence: sequence) == UInt8(row[3], radix: 16), "\(row[0])")
        }
    }

    @Test("MD4 gives the digests that RFC 1320 publishes")
    func publishedDigests() {
        let digest = MD4.digest(of: Array("abc".utf8))
        #expect(digest == SIMD4(0xA448_017A, 0xAF21_D852, 0x5FC1_0AE8, 0x7AA6_729D).byteSwappedWords)
        #expect(MD4.digest(of: []) == SIMD4(0x31D6_CFE0, 0xD16A_E931, 0xB73C_59D7, 0xE0C0_89C0).byteSwappedWords)
    }
}

extension SIMD4<UInt32> {
    /// The four words with their bytes in the other order, as RFC 1320 prints a digest.
    fileprivate var byteSwappedWords: Self {
        Self(x.byteSwapped, y.byteSwapped, z.byteSwapped, w.byteSwapped)
    }
}
