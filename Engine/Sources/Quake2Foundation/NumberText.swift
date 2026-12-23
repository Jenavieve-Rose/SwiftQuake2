// SPDX-License-Identifier: GPL-2.0-or-later

extension Int32 {
    /// Creates an integer the way the retail game's `(int)` did, with the fraction dropped.
    ///
    /// C doesn't say what happens to a number that doesn't fit. The x86 instruction gives the smallest integer,
    /// and so does this; arm64's own gives the nearest one.
    ///
    /// ```swift
    /// Int32(truncatingLikeX86: -2.7)  // -2
    /// Int32(truncatingLikeX86: 1e10)  // Int32.min
    /// ```
    ///
    /// - Parameter value: Any number, infinity and not-a-number included.
    public init(truncatingLikeX86 value: Double) {
        self = Int32(exactly: value.rounded(.towardZero)) ?? .min
    }

    /// Creates an integer from the front of a text, as the retail game's `atoi` did.
    ///
    /// It skips spaces, then reads a sign and digits, and ignores the rest. A number that is too large wraps around.
    ///
    /// ```swift
    /// Int32(cText: "34 players")  // 34
    /// ```
    ///
    /// - Parameter cText: The text. The result is 0 if it doesn't start with a number.
    public init(cText: String) {
        var rest = cText.utf8.drop { $0 == 32 || (9...13).contains($0) }
        let isNegative = rest.first == UInt8(ascii: "-")
        if isNegative || rest.first == UInt8(ascii: "+") { rest = rest.dropFirst() }
        var number: Int32 = 0
        for digit in rest.prefix(while: \.isASCIIDigit) { number = number &* 10 &+ Int32(digit - UInt8(ascii: "0")) }
        self = isNegative ? 0 &- number : number
    }
}

extension Double {
    /// Creates a number from the front of a text, as C's `atof` does.
    ///
    /// It skips spaces, then reads a sign, digits with a decimal point, and an exponent, and ignores the rest.
    /// Like the retail game's library, it doesn't know hexadecimal numbers, `inf` or `nan`.
    ///
    /// ```swift
    /// Double(cText: " 2.5 seconds")  // 2.5
    /// ```
    ///
    /// - Parameter cText: The text. The result is 0 if it doesn't start with a number.
    public init(cText: String) {
        var rest = cText.utf8.drop { $0 == 32 || (9...13).contains($0) }
        var number = ""
        if let sign = rest.first, sign == UInt8(ascii: "-") || sign == UInt8(ascii: "+") {
            number.unicodeScalars.append(Unicode.Scalar(sign))
            rest = rest.dropFirst()
        }
        let whole = rest.prefix(while: \.isASCIIDigit)
        rest = rest.dropFirst(whole.count)
        var fraction = rest.prefix(0)
        if rest.first == UInt8(ascii: ".") {
            fraction = rest.dropFirst().prefix(while: \.isASCIIDigit)
            rest = rest.dropFirst(1 + fraction.count)
        }
        guard !whole.isEmpty || !fraction.isEmpty else {
            self = 0
            return
        }
        number += "0\(Substring(whole)).\(Substring(fraction))0"
        if let mark = rest.first, mark.asciiLowercased == UInt8(ascii: "e") {
            rest = rest.dropFirst()
            let sign = rest.prefix { $0 == UInt8(ascii: "-") || $0 == UInt8(ascii: "+") }.prefix(1)
            let digits = rest.dropFirst(sign.count).prefix(while: \.isASCIIDigit)
            if !digits.isEmpty { number += "e\(Substring(sign))\(Substring(digits))" }
        }
        self = Double(number) ?? 0
    }
}

extension UInt8 {
    /// A Boolean value that indicates whether the byte is one of the digits 0 to 9.
    fileprivate var isASCIIDigit: Bool {
        (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(self)
    }
}

extension Float {
    /// The number with six decimals, exactly as C's `%f` writes it.
    ///
    /// Every finite number of this type is a whole number of 2 to the power of -149, so the text can be worked
    /// out with integers alone. A half goes to the even digit.
    public var fixedPointText: String {
        guard isFinite else { return isNaN ? "nan" : self < 0 ? "-inf" : "inf" }
        let sign = self.sign == .minus ? "-" : ""
        // The value is significand * 2^power, with a significand below 2^24.
        let isSubnormal = exponentBitPattern == 0
        let significand = UInt128(significandBitPattern | (isSubnormal ? 0 : 1 << 23))
        let power = Int(isSubnormal ? 1 : exponentBitPattern) - 150
        guard power < 0 else { return "\(sign)\(significand << power).000000" }

        let scaled = significand * 1_000_000
        let shift = min(-power, 127)
        let quotient = scaled >> shift
        let remainder = scaled - quotient << shift
        let half = UInt128(1) << (shift - 1)
        let roundsUp = remainder > half || (remainder == half && !quotient.isMultiple(of: 2))
        let millionths = quotient + (roundsUp ? 1 : 0)
        let decimals = String(millionths % 1_000_000)
        return "\(sign)\(millionths / 1_000_000)." + String(repeating: "0", count: 6 - decimals.count) + decimals
    }
}
