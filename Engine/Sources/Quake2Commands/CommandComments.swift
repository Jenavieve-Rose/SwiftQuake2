// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation

extension ArraySlice<UInt8> {
    /// Returns whether a comment begins at a place outside quotation marks.
    ///
    /// `TextParser` finds a comment where a word would start: at the start of the text, after a space, or right
    /// after a closing quotation mark.
    ///
    /// - Parameter index: The place, within the slice.
    /// - Returns: `true` if `//` stands there at the start of a word.
    func startsComment(at index: Int) -> Bool {
        guard self[index...].starts(with: "//".utf8) else { return false }
        guard index > startIndex else { return true }
        return self[index - 1].isWordSeparator || self[index - 1] == UInt8(ascii: "\"")
    }
}
