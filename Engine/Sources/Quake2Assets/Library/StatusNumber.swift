// SPDX-License-Identifier: GPL-2.0-or-later
// sb_nums and SCR_DrawField of id's client/cl_scrn.c.

/// The big digits of the status bar, each a picture of its own.
///
/// ```swift
/// StatusNumber.normal.pictures(for: -7, width: 3)  // num_minus, num_7
/// ```
public enum StatusNumber: String, CaseIterable, Sendable {
    /// The usual digits.
    case normal = "num_"

    /// The red digits of a low value.
    case alternate = "anum_"

    /// The most digits that a number has on the screen.
    public static let maximumWidth = 5

    /// The names of all pictures of the font, from 0 to 9 and then the minus sign.
    public var allPictures: [String] {
        (0...9).map { "\(rawValue)\($0)" } + ["\(rawValue)minus"]
    }

    /// Returns the pictures of a number.
    ///
    /// - Parameters:
    ///   - value: The number.
    ///   - width: The most digits there is room for, with the minus sign. Those that come after are left out.
    /// - Returns: The names of the pictures from left to right.
    public func pictures(for value: Int, width: Int) -> [String] {
        String(value).prefix(max(0, min(width, Self.maximumWidth))).map {
            $0 == "-" ? "\(rawValue)minus" : "\(rawValue)\($0)"
        }
    }
}
