// SPDX-License-Identifier: GPL-2.0-or-later

/// The engine's text is bytes: id's code gives none of them a meaning beyond ASCII, and the console font draws all
/// 256. A string of the port holds each byte as the Unicode scalar with the same value, which is Latin-1, so text
/// from a file or the network survives the way in and out unchanged.
extension String {
    /// Creates a string with a scalar for each byte.
    ///
    /// ```swift
    /// String(latin1: [0x63, 0x61, 0x66, 0xE9])  // "café"
    /// ```
    ///
    /// - Parameter bytes: Any bytes, zeros included.
    public init(latin1 bytes: some Sequence<UInt8>) {
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: bytes.lazy.map { Unicode.Scalar($0) })
        self.init(scalars)
    }

    /// Creates a string from the bytes in front of the first zero, as C reads a `char` array.
    ///
    /// - Parameter bytes: The array, with or without a zero in it.
    public init(latin1Until0 bytes: some Sequence<UInt8>) {
        self.init(latin1: bytes.prefix { $0 != 0 })
    }

    /// The bytes that the string stands for, with a question mark for any scalar above 255.
    ///
    /// - Complexity: O(*n*), where *n* is the length of the string.
    public var latin1Bytes: [UInt8] {
        unicodeScalars.map { UInt8(exactly: $0.value) ?? UInt8(ascii: "?") }
    }

    /// The string with the letters A to Z as small ones and every other character unchanged.
    ///
    /// - Complexity: O(*n*), where *n* is the length of the string.
    public var lowercasedASCII: String {
        String(latin1: latin1Bytes.map(\.asciiLowercased))
    }

    /// Returns whether two strings differ in nothing but the case of the letters A to Z (`Q_strcasecmp`).
    ///
    /// - Parameter other: The string to compare with.
    /// - Returns: `true` if they are the same but for ASCII case.
    public func isEqualIgnoringASCIICase(to other: String) -> Bool {
        utf8.elementsEqual(other.utf8) { $0.asciiLowercased == $1.asciiLowercased }
    }
}

extension UInt8 {
    /// The byte as a small letter if it is one of A to Z, and unchanged if not.
    public var asciiLowercased: UInt8 {
        (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(self) ? self + 32 : self
    }

    /// A Boolean value that indicates whether the byte separates words: a space or a control character.
    ///
    /// id's `char` is signed, so its code also counted the bytes from 128 up (bug B-1.14).
    public var isWordSeparator: Bool {
        self <= 32
    }
}
