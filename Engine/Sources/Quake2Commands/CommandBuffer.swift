// SPDX-License-Identifier: GPL-2.0-or-later
// The Cbuf_ functions of id's qcommon/cmd.c.
import Quake2Foundation

/// The commands that wait to run, one after the other (`cmd_text`).
///
/// Keys, scripts, aliases and servers all add text here. A new line or a semicolon ends a command.
///
/// ```swift
/// var buffer = CommandBuffer()
/// try buffer.append("map base1; god\n")
/// while let line = buffer.nextLine() { run(line) }
/// ```
public struct CommandBuffer: Sendable {
    /// The size of id's buffer in bytes (`cmd_text_buf`).
    public static let maximumLength = 8192

    /// The text that waits.
    private var bytes: [UInt8] = []

    /// The text that was put aside while the map changes (`defer_text_buf`).
    private var deferred: [UInt8] = []

    /// Creates an empty buffer.
    public init() {}

    /// The number of bytes that wait.
    public var count: Int {
        bytes.count
    }

    /// Adds a text behind what waits (`Cbuf_AddText`).
    ///
    /// - Parameter text: The commands, with the new line or semicolon that ends them.
    /// - Throws: ``CommandBufferError/appendOverflow`` if the buffer would be full. The text is then left out.
    public mutating func append(_ text: String) throws(CommandBufferError) {
        let addition = text.latin1Bytes
        guard bytes.count + addition.count < Self.maximumLength else { throw .appendOverflow }
        bytes += addition
    }

    /// Adds a text in front of what waits (`Cbuf_InsertText`).
    ///
    /// - Parameter text: The commands. No new line is added.
    /// - Throws: ``CommandBufferError/insertOverflow`` if the text doesn't fit. It is then left out, and what waited
    ///   stays; id's code stopped the whole game (bug B-0.3).
    public mutating func insert(_ text: String) throws(CommandBufferError) {
        try insert(text.latin1Bytes)
    }

    /// Puts everything that waits aside, so that it runs after the next map has started (`Cbuf_CopyToDefer`).
    public mutating func deferAll() {
        deferred = bytes
        bytes = []
    }

    /// Puts what ``deferAll()`` put aside in front of what waits (`Cbuf_InsertFromDefer`).
    ///
    /// - Throws: ``CommandBufferError/insertOverflow`` if the text no longer fits. It is then lost.
    public mutating func restoreDeferred() throws(CommandBufferError) {
        let text = deferred
        deferred = []
        try insert(text)
    }

    /// Takes the next command (the splitting in `Cbuf_Execute`).
    ///
    /// A semicolon ends a command unless it stands in quotation marks or in a comment. In id's code one in a
    /// comment did as well (bug B-1.13).
    ///
    /// - Returns: The command without what ended it, or `nil` if nothing waits.
    public mutating func nextLine() -> [UInt8]? {
        guard !bytes.isEmpty else { return nil }
        var isInQuotes = false
        var isInComment = false
        var end = 0
        while end < bytes.count, bytes[end] != UInt8(ascii: "\n") {
            if !isInQuotes, bytes[...].startsComment(at: end) { isInComment = true }
            if !isInComment {
                if bytes[end] == UInt8(ascii: "\"") { isInQuotes.toggle() }
                if bytes[end] == UInt8(ascii: ";"), !isInQuotes { break }
            }
            end += 1
        }
        let line = Array(bytes[..<end])
        bytes.removeFirst(min(end + 1, bytes.count))
        return line
    }

    /// Adds bytes in front of what waits.
    ///
    /// - Parameter text: The commands.
    /// - Throws: ``CommandBufferError/insertOverflow`` if they don't fit.
    private mutating func insert(_ text: [UInt8]) throws(CommandBufferError) {
        guard text.count < Self.maximumLength, bytes.count + text.count <= Self.maximumLength else {
            throw .insertOverflow
        }
        bytes.insert(contentsOf: text, at: 0)
    }
}

/// A reason why ``CommandBuffer`` leaves a text out.
public enum CommandBufferError: Error, Hashable, Sendable {
    /// There is no room behind the commands that wait.
    case appendOverflow

    /// There is no room in front of the commands that wait.
    case insertOverflow

    /// The message for the console, with its line end.
    ///
    /// The first is id's.
    public var message: String {
        switch self {
        case .appendOverflow: "Cbuf_AddText: overflow\n"
        case .insertOverflow: "Cbuf_InsertText: overflow\n"
        }
    }
}
