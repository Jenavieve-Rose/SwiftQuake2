// SPDX-License-Identifier: GPL-2.0-or-later

/// The error for data that isn't what its format says: a damaged file, or a hostile message.
///
/// It names the place, so a player can see which file is broken and a programmer which field.
///
/// ```swift
/// throw reader.malformed("the texture index \(index) is out of range")
/// ```
public struct MalformedDataError: Error, Hashable, Sendable, CustomStringConvertible {
    /// What is wrong at the place.
    public enum Reason: Hashable, Sendable {
        /// The data ends before the value does.
        case truncated(needed: Int, available: Int)

        /// A value isn't allowed, for the reason given.
        case invalid(String)
    }

    /// The file or message that the data came from.
    public let file: String

    /// The part of the file, such as the name of a lump.
    public let section: String

    /// The position in the file, in bytes from its start.
    public let offset: Int

    /// What is wrong.
    public let reason: Reason

    /// Creates an error.
    ///
    /// - Parameters:
    ///   - file: The file or message.
    ///   - section: The part of the file.
    ///   - offset: The position in bytes from the start of the file.
    ///   - reason: What is wrong.
    public init(file: String, section: String, offset: Int, reason: Reason) {
        self.file = file
        self.section = section
        self.offset = offset
        self.reason = reason
    }

    /// The error in one line, for the console.
    public var description: String {
        let detail =
            switch reason {
            case .truncated(let needed, let available): "needs \(needed) bytes, but \(available) are left"
            case .invalid(let text): text
            }
        return "\(file): \(section) at byte \(offset): \(detail)"
    }
}
