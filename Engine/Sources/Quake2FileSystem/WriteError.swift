// SPDX-License-Identifier: GPL-2.0-or-later

/// A reason why a file isn't written.
///
/// ```swift
/// do { try location.write(bytes, to: path) } catch { console.print("\(error)\n") }
/// ```
public enum WriteError: Error, Hashable, Sendable, CustomStringConvertible {
    /// The name could lead out of the write folder.
    case unsafePath(String)

    /// A server may not send this kind of file.
    case notDownloadable(String)

    /// The write folder would lie in the player's data, or around it.
    case insideGameData

    /// The disk refused, or a symbolic link is in the way.
    case disk(path: String, reason: String)

    /// The reason in one line, for the console.
    public var description: String {
        switch self {
        case .unsafePath(let name): "Refusing to write to \(name)"
        case .notDownloadable(let name): "Refusing to download \(name)"
        case .insideGameData: "The folder for saved games can't be the game's data folder, in it or around it"
        case .disk(let path, let reason): "Couldn't write \(path): \(reason)"
        }
    }
}
