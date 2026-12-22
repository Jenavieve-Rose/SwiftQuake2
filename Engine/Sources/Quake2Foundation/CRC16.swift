// SPDX-License-Identifier: GPL-2.0-or-later
// id's qcommon/crc.c.

/// The 16-bit CCITT checksum that id's code calls `CRC_Block`.
///
/// ```swift
/// CRC16.checksum(of: Array("123456789".utf8))  // 0x29B1
/// ```
public enum CRC16 {
    /// The checksum of no bytes (`CRC_INIT_VALUE`).
    private static let initialValue: UInt16 = 0xFFFF

    /// The CCITT polynomial, x^16 + x^12 + x^5 + 1, which id's table was made from.
    private static let polynomial: UInt16 = 0x1021

    /// What each value of the high byte adds (`crctable`).
    private static let table: [UInt16] = (0..<256).map { index in
        (0..<8).reduce(UInt16(index) << 8) { value, _ in
            value & 0x8000 == 0 ? value << 1 : value << 1 ^ polynomial
        }
    }

    /// Returns the checksum of some bytes.
    ///
    /// - Parameter bytes: The bytes.
    /// - Returns: The checksum.
    public static func checksum(of bytes: some Sequence<UInt8>) -> UInt16 {
        bytes.reduce(initialValue) { value, byte in
            value << 8 ^ table[Int(UInt8(value >> 8) ^ byte)]
        }
    }
}
