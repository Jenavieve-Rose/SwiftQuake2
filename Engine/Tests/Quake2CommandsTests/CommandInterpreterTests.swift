// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Commands
import Quake2Foundation
import Testing

@Suite("Command interpreter")
struct CommandInterpreterTests {
    /// The commands of these tests.
    private enum Handler {
        /// Shows its arguments.
        case show
    }

    /// Returns an interpreter that knows the command `show`.
    ///
    /// - Returns: The interpreter.
    private func makeInterpreter() -> CommandInterpreter<Handler> {
        var interpreter = CommandInterpreter<Handler>()
        interpreter.register("show", handler: .show)
        return interpreter
    }

    /// Runs one frame and returns the argument text of each `show`.
    ///
    /// - Parameter interpreter: The interpreter.
    /// - Returns: The texts in order.
    private func shown(_ interpreter: inout CommandInterpreter<Handler>) -> [String] {
        var result: [String] = []
        while let action = interpreter.nextAction() {
            if case .run(.show, let line) = action { result.append(line.argumentText) }
        }
        return result
    }

    @Test("B-0.5: a line of 1,024 characters is skipped with a message, and the next one runs")
    func longLine() {
        var interpreter = makeInterpreter()
        interpreter.append("show " + String(repeating: "x", count: 1019) + "\nshow next\n")
        #expect(shown(&interpreter) == ["next"])
        #expect(interpreter.takeOutput() == "Line exceeded 1024 chars, discarded.\n")
    }

    @Test("B-0.3: an insert that doesn't fit is dropped with a message")
    func insertOverflow() {
        var interpreter = makeInterpreter()
        for _ in 0..<800 { interpreter.append("show aaaa\n") }
        interpreter.runScript(named: "big.cfg", contents: Array(repeating: UInt8(ascii: "\n"), count: 500))
        #expect(interpreter.takeOutput() == "execing big.cfg\nCbuf_InsertText: overflow\n")
        #expect(shown(&interpreter).count == 800)
    }

    @Test("B-1.4: a long command for the server goes out whole")
    func forwardedCommand() {
        var interpreter = makeInterpreter()
        interpreter.registerForwarded("kill")
        let text = String(repeating: "x", count: 120)
        let words = Array(repeating: text, count: 8).joined(separator: " ")
        interpreter.append("kill \(words) \(String(repeating: "y", count: 50))\n")
        guard case .forwardToServer(let line)? = interpreter.nextAction() else {
            Issue.record("the command wasn't forwarded")
            return
        }
        #expect(line.name == "cmd")
        #expect(line.arguments.count == 11)
        #expect(line.argumentText.hasPrefix("kill x"))
        #expect(line.argumentText.hasSuffix("yy"))
    }

    @Test("A command for the server goes through cmd when there is one")
    func forwardedThroughCommand() {
        var interpreter = makeInterpreter()
        interpreter.registerForwarded("kill")
        interpreter.register("cmd", handler: .show)
        interpreter.append("kill me now\n")
        #expect(shown(&interpreter) == ["kill me now"])
    }

    @Test("B-1.8: the last line of a script without a new line runs by itself", arguments: ["show a", "show a\n"])
    func scriptEnding(contents: String) {
        var interpreter = makeInterpreter()
        interpreter.append("show b\n")
        interpreter.runScript(named: "x.cfg", contents: contents.latin1Bytes)
        #expect(shown(&interpreter) == ["a", "b"])
    }

    @Test("A script that isn't there says so")
    func missingScript() {
        var interpreter = makeInterpreter()
        interpreter.runScript(named: "x.cfg", contents: nil)
        #expect(interpreter.takeOutput() == "couldn't exec x.cfg\n")
    }

    @Test(
        "B-1.17: aliases that call themselves end, however many there are",
        arguments: ["a;a", "a;show between;a;a", "double"])
    func aliasLoops(line: String) {
        var interpreter = makeInterpreter()
        interpreter.append("alias a a\nalias double \"double;double\"\n\(line)\n")
        _ = shown(&interpreter)
        let output = interpreter.takeOutput()
        #expect(output.hasPrefix("ALIAS_LOOP_COUNT\n"))
        #expect(output.components(separatedBy: "Too many aliases and scripts").count == 2)
        interpreter.append("alias b \"show works again\"\nb\n")
        #expect(shown(&interpreter) == ["works again"])
    }

    @Test("B-1.17: a script that runs itself ends")
    func scriptLoop() {
        var interpreter = makeInterpreter()
        interpreter.append("exec a.cfg\nshow after\n")
        var loads = 0
        var texts: [String] = []
        while loads < 2000, let action = interpreter.nextAction() {
            switch action {
            case .loadScript(let name):
                loads += 1
                interpreter.runScript(named: name, contents: "exec a.cfg\n".latin1Bytes)
            case .run(.show, let line): texts.append(line.argumentText)
            default: Issue.record("an action that nothing asked for")
            }
        }
        #expect(loads == 1024)
        #expect(texts == ["after"])
    }

    @Test("B-1.17: 1,000 aliases in one frame all run but the 16th, as in retail")
    func manyAliases() {
        var interpreter = makeInterpreter()
        interpreter.append("alias a \"show x\"\n" + String(repeating: "a\n", count: 1000))
        #expect(shown(&interpreter).count == 999)
        #expect(interpreter.takeOutput() == "ALIAS_LOOP_COUNT\n")
    }

    @Test("Setting game with no server running asks for the new folder before the next command")
    func gameFolder() {
        var interpreter = makeInterpreter()
        interpreter.variables.register("game", default: "", flags: [.latch, .serverInfo])
        interpreter.append("game xatrix\nshow after\n")
        guard case .changeGameFolder("xatrix")? = interpreter.nextAction() else {
            Issue.record("the folder didn't change")
            return
        }
        #expect(shown(&interpreter) == ["after"])
    }

    @Test("Completion looks at commands before variables")
    func completion() {
        var interpreter = makeInterpreter()
        interpreter.variables.register("sensitivity", default: "3", flags: [])
        #expect(interpreter.completion(for: "sh") == "show")
        #expect(interpreter.completion(for: "sen") == "sensitivity")
        #expect(interpreter.completion(for: "zz") == nil)
    }
}
