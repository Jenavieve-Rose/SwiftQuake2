// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Testing

@Suite("Whole numbers in texts")
struct NumberTextTests {
    @Test(
        "A number is read as retail's atoi did",
        arguments: [
            ("42", 42), ("-7", -7), ("+5", 5), ("  12", 12), ("34abc", 34), ("2.9", 2), ("", 0), ("abc", 0),
            ("2147483647", 2_147_483_647), ("2147483648", -2_147_483_648), ("4294967297", 1),
        ] as [(String, Int32)])
    func reading(text: String, number: Int32) {
        #expect(Int32(cText: text) == number)
    }
}
