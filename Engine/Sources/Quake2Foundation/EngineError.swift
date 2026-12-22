// SPDX-License-Identifier: GPL-2.0-or-later
// The error codes of id's qcommon/qcommon.h and the messages of Com_Error.

/// An error that ends what the engine is doing (`Com_Error`).
///
/// id's code jumps out of the frame. The port throws, and the host decides at the top of the frame what closes.
///
/// ```swift
/// throw EngineError.drop("Couldn't load \(name)")
/// ```
public enum EngineError: Error, Hashable, Sendable {
    /// The game ends, and the player is back at the console (`ERR_DROP`).
    case drop(String)

    /// The program ends, with a message (`ERR_FATAL`).
    case fatal(String)

    /// The connection ends because the server said so, which isn't a fault (`ERR_DISCONNECT`).
    case disconnect(String)

    /// What the console shows, with its line ends, or an empty string if id's code prints nothing.
    public var consoleText: String {
        guard case .drop(let message) = self else { return "" }
        let line = String(repeating: "*", count: 20)
        return "\(line)\nERROR: \(message)\n\(line)\n"
    }

    /// The last message of a server that stops for this error, or `nil` if the server doesn't stop.
    public var serverFarewell: String? {
        switch self {
        case .drop(let message): "Server crashed: \(message)\n"
        case .fatal(let message): "Server fatal crashed: \(message)\n"
        case .disconnect: nil
        }
    }
}
