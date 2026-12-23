// SPDX-License-Identifier: GPL-2.0-or-later

/// Gives changed Ogg files right check values again.
///
/// A decoder refuses a page with a wrong check value at once, so a test that damages what lies in the page has to
/// repair the value first.
///
/// ```swift
/// bytes[4000] ^= 1
/// let track = try? VorbisStream(OggRepair.repaired(bytes), name: "test.ogg")
/// ```
public enum OggRepair {
    /// Returns a file with the right check value in every page.
    ///
    /// - Parameter bytes: The file. Pages are found by following their lengths from the start.
    /// - Returns: The file, repaired up to the first place where a page should be and isn't.
    public static func repaired(_ bytes: [UInt8]) -> [UInt8] {
        var bytes = bytes
        var start = 0
        while start + 27 <= bytes.count, bytes[start..<start + 4].elementsEqual("OggS".utf8) {
            let tableEnd = start + 27 + Int(bytes[start + 26])
            guard tableEnd <= bytes.count else { break }
            let end = bytes[start + 27..<tableEnd].reduce(tableEnd) { $0 + Int($1) }
            guard end <= bytes.count else { break }
            for index in 22..<26 { bytes[start + index] = 0 }
            var value: UInt32 = 0
            for byte in bytes[start..<end] {
                value ^= UInt32(byte) << 24
                for _ in 0..<8 { value = value << 1 ^ (value >> 31) &* 0x04C1_1DB7 }
            }
            for index in 0..<4 {
                bytes[start + 22 + index] = UInt8(truncatingIfNeeded: value >> UInt32(8 * index))
            }
            start = end
        }
        return bytes
    }
}
