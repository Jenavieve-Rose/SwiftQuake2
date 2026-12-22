// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Testing

@Suite("Command buffer")
struct CommandBufferTests {
    /// Returns every line of a text, as the buffer splits it.
    ///
    /// - Parameter text: The commands.
    /// - Returns: The lines.
    /// - Throws: ``CommandBufferError`` if the text doesn't fit.
    private func lines(_ text: String) throws -> [String] {
        var buffer = CommandBuffer()
        try buffer.append(text)
        var result: [String] = []
        while let line = buffer.nextLine() { result.append(String(latin1: line)) }
        return result
    }

    @Test("T1.1: the buffer refuses a text that would fill it")
    func appendLimit() throws {
        var buffer = CommandBuffer()
        try buffer.append(String(repeating: "a", count: 8000))
        #expect(throws: CommandBufferError.appendOverflow) { try buffer.append(String(repeating: "b", count: 192)) }
        try buffer.append(String(repeating: "b", count: 191))
        #expect(buffer.count == 8191)
    }

    @Test("B-0.3: an insert that doesn't fit is dropped, and what waits stays")
    func insertLimit() throws {
        var buffer = CommandBuffer()
        try buffer.append(String(repeating: "a", count: 8000) + "\n")
        #expect(throws: CommandBufferError.insertOverflow) { try buffer.insert(String(repeating: "b", count: 192)) }
        #expect(buffer.count == 8001)
        try buffer.insert(String(repeating: "b", count: 190) + "\n")
        #expect(buffer.count == 8192)
        #expect(buffer.nextLine()?.count == 190)
    }

    @Test("B-0.3: an exactly full buffer can wait for the next map")
    func deferFullBuffer() throws {
        var buffer = CommandBuffer()
        try buffer.append(String(repeating: "a", count: 8001))
        try buffer.insert(String(repeating: "b", count: 191))
        buffer.deferAll()
        #expect(buffer.count == 0)
        #expect(throws: CommandBufferError.insertOverflow) { try buffer.restoreDeferred() }
        #expect(buffer.count == 0)
    }

    @Test("B-1.13: a semicolon in a comment doesn't end the command")
    func comments() throws {
        #expect(try lines("a // b; c\nd") == ["a // b; c", "d"])
        #expect(try lines("a; // it's 5\"; b\nc;d") == ["a", " // it's 5\"; b", "c", "d"])
        #expect(try lines("//;a") == ["//;a"])
        #expect(try lines("a \"x\"// b;c") == ["a \"x\"// b;c"])
    }

    @Test("Two slashes inside a word or quotation marks aren't a comment")
    func notComments() throws {
        #expect(try lines("a x//y; b") == ["a x//y", " b"])
        #expect(try lines("a \" // \"; b") == ["a \" // \"", " b"])
    }
}
