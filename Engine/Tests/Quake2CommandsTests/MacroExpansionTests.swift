// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Testing

@Suite("Macro expansion")
struct MacroExpansionTests {
    /// Returns a line with its macros replaced.
    ///
    /// - Parameters:
    ///   - line: The line.
    ///   - values: The variables by name.
    /// - Returns: The new line.
    /// - Throws: ``MacroExpansionError`` if the line is refused.
    private func expand(_ line: String, _ values: [String: String] = [:]) throws -> String {
        String(latin1: try MacroExpansion.expand(line.latin1Bytes[...]) { values[$0] ?? "" })
    }

    @Test("B-1.4: a name that starts with an unclosed quotation mark is refused")
    func unclosedName() {
        #expect(throws: MacroExpansionError.unmatchedQuote) { try expand("say $\"") }
        #expect(throws: MacroExpansionError.unmatchedQuote) { try expand("say $\"name") }
        #expect(throws: MacroExpansionError.unmatchedQuote) { try expand("say $ \"") }
    }

    @Test("B-1.7: the limit counts the line as it is after the name has gone")
    func realLength() throws {
        let name = String(repeating: "n", count: 100)
        let text = String(repeating: "x", count: 900)
        #expect(try expand("\(text) $\(name)", [name: "short"]) == "\(text) short")
        #expect(throws: MacroExpansionError.expandedLineTooLong) {
            try expand("\(text) $v", ["v": String(repeating: "y", count: 123)])
        }
        #expect(try expand("\(text) $v", ["v": String(repeating: "y", count: 122)]).count == 1023)
    }

    @Test("A value can hold another macro, but not for ever")
    func nested() throws {
        #expect(try expand("say $a", ["a": "$b", "b": "c"]) == "say c")
        #expect(throws: MacroExpansionError.loop) { try expand("say $a", ["a": "$a"]) }
    }

    @Test("A quotation mark in a comment doesn't count")
    func commentQuote() throws {
        #expect(try expand("say hi // 5\" pipe") == "say hi // 5\" pipe")
        #expect(throws: MacroExpansionError.unmatchedQuote) { try expand("say 5\" pipe") }
    }

    @Test("B-1.3: a macro never gives a password away")
    func passwords() {
        var interpreter = CommandInterpreter<Void>()
        for name in ["rcon_password", "password", "spectator_password"] {
            interpreter.variables.register(name, default: "secret", flags: [])
            interpreter.variables.register("copy", default: "$\(name)", flags: [])
        }
        interpreter.append("say $rcon_password $password $spectator_password $copy x\n")
        guard case .forwardToServer(let line)? = interpreter.nextAction() else {
            Issue.record("the command wasn't forwarded")
            return
        }
        #expect(line.arguments == ["say", "x"])
    }

    @Test("B-1.3: text from a player is split without looking at any variable")
    func playerText() {
        #expect(CommandLine("say $rcon_password").arguments == ["say", "$rcon_password"])
    }
}
