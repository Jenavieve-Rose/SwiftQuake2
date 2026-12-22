// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Game random numbers")
struct GameRandomTests {
    @Test("T1.8: 10,000 numbers and their two forms are those of Microsoft's rand", .tags(.parity))
    func sequence() throws {
        let rows = try Fixture(named: "reference-random.tsv").rows
        var expected = Dictionary(uniqueKeysWithValues: rows.map { ($0[0], $0) })
        var random = GameRandom()
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for call in 1...10_000 {
            var unit = random
            var signed = random
            let value = random.next()
            hash = (hash ^ UInt64(value & 0xFF)) &* 0x100_0000_01B3
            hash = (hash ^ UInt64(value >> 8)) &* 0x100_0000_01B3
            guard let row = expected.removeValue(forKey: String(call)) else { continue }
            #expect(String(value) == row[1])
            #expect(hash == UInt64(row[2], radix: 16), "call \(call)")
            #expect(unit.unitValue().bitPattern == UInt32(row[3], radix: 16))
            #expect(signed.signedValue().bitPattern == UInt64(row[4], radix: 16))
        }
        #expect(expected.isEmpty)
        #expect(random.callCount == 10_000)
    }

    @Test("The first numbers are those that Visual C++ programs have always printed")
    func publishedNumbers() {
        var random = GameRandom()
        let numbers = (0..<10).map { _ in random.next() }
        #expect(numbers == [41, 18467, 6334, 26500, 19169, 15724, 11478, 29358, 26962, 24464])
    }
}
