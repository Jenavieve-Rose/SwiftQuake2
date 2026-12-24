// SPDX-License-Identifier: GPL-2.0-or-later

extension String {
    /// A Boolean value that indicates whether the text can stand between quotes in a console command.
    ///
    /// Maps and saved games are other people's files. A new line or a quote in one of their texts would end the command
    /// that the text is put into, and the rest would run as a command of its own (bugs B-9.19 and B-9.24).
    ///
    /// ```swift
    /// "base2$base1".isPlainText      // true
    /// "base2\nquit".isPlainText      // false
    /// ```
    ///
    /// - Complexity: O(*n*), where *n* is the length of the text.
    public var isPlainText: Bool {
        unicodeScalars.allSatisfy { $0.value >= 32 && $0.value != 127 && $0 != "\"" } && unicodeScalars.count < 128
    }

    /// A Boolean value that indicates whether the text can be the next map in a `gamemap` command.
    ///
    /// - Complexity: O(*n*), where *n* is the length of the text.
    public var isMapCommand: Bool { isPlainText && !contains(";") }
}
