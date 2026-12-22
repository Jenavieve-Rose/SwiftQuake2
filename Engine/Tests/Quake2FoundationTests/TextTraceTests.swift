// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2TestSupport
import Testing

@Suite("Text against the reference")
struct TextTraceTests {
    @Test("T1.3, T1.4: tokens, paths and info strings are those of id's q_shared.c", .tags(.parity))
    func textScript() throws {
        var trace = Trace()
        var info = InfoString()
        for step in try TraceScript(named: "text.script").steps {
            trace.begin(step)
            switch step.word {
            case "parse":
                var parser = TextParser(step[0])
                while let token = parser.next() { trace.add("token", token) }
            case "strip": trace.add("path", GamePath.removingExtension(step[0]))
            case "directory": trace.add("path", GamePath.directory(of: step[0]))
            case "compare": trace.add("order", step[0].isEqualIgnoringASCIICase(to: step[1]) ? "0" : "-1")
            case "valid": trace.add("valid", InfoString(text: step[0]).isValid ? "1" : "0")
            case "clear", "set", "remove", "get", "list": run(step, on: &info, into: &trace)
            default: Issue.record("unknown step \(step.word)")
            }
        }
        #expect(try trace.difference(from: Fixture(named: "reference-text.tsv")) == nil)
    }

    /// Runs a step that works on the script's info string.
    ///
    /// - Parameters:
    ///   - step: The step.
    ///   - info: The info string.
    ///   - trace: The trace that takes what happens.
    private func run(_ step: TraceScript.Step, on info: inout InfoString, into trace: inout Trace) {
        switch step.word {
        case "clear": info = InfoString()
        case "get": trace.add("value", info[step[0]] ?? "")
        case "list": trace.print(info.listing)
        case "remove":
            info.removeValue(forKey: step[0])
            trace.add("info", info.text)
        default:
            do throws(InfoStringError) {
                try info.set(step[1], forKey: step[0])
            } catch {
                trace.print(error.message)
            }
            trace.add("info", info.text)
        }
    }
}
