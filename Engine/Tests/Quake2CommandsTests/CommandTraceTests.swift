// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Quake2TestSupport
import Testing

/// Runs the scripts of `core_verbs.c` on the port, and records what happens as the reference does.
private struct CommandTraceRunner {
    /// The one thing that a test's commands do.
    enum Probe {
        /// Writes the command and its arguments into the trace.
        case record
    }

    /// The port's commands and variables.
    var interpreter = CommandInterpreter<Probe>()

    /// What has happened.
    var trace = Trace()

    /// The files that `exec` can find, by name.
    var files: [String: String] = [:]

    /// The command line that the last `early` step left, for the next one.
    var launch = LaunchArguments()

    /// Runs a whole script.
    ///
    /// - Parameter name: The script's name without its extension.
    /// - Returns: The first difference from the reference, or `nil` if there is none.
    /// - Throws: An error if a file can't be read.
    mutating func run(_ name: String) throws -> String? {
        for step in try TraceScript(named: "\(name).script").steps {
            trace.begin(step)
            guard try runCommandStep(step) || runVariableStep(step) || runQuery(step) else {
                Issue.record("unknown step \(step.word)")
                continue
            }
            trace.print(interpreter.takeOutput())
        }
        return try trace.difference(from: Fixture(named: "reference-\(name).tsv"))
    }

    /// Does what an action asks for, as the reference's stand-ins do.
    ///
    /// - Parameter action: The action.
    mutating func perform(_ action: CommandAction<Probe>) {
        trace.print(interpreter.takeOutput())
        switch action {
        case .run(.record, let line): record(line)
        case .loadScript(let name): interpreter.runScript(named: name, contents: files[name].map(\.latin1Bytes))
        case .forwardToServer(let line): trace.print("Unknown command \"\(line.name)\"\n")
        case .changeGameFolder: break
        }
    }

    /// Writes a command and its arguments into the trace.
    ///
    /// - Parameter line: The command.
    mutating func record(_ line: CommandLine) {
        trace.add("command", line.name)
        for argument in line.arguments.dropFirst() { trace.add("argument", argument) }
        trace.add("arguments", line.argumentText)
    }

    /// Runs a step that works on commands.
    ///
    /// - Parameter step: The step.
    /// - Returns: Whether the step was one of these.
    /// - Throws: ``EngineError`` if the command line is refused.
    mutating func runCommandStep(_ step: TraceScript.Step) throws -> Bool {
        switch step.word {
        case "register": interpreter.register(step[0], handler: .record)
        case "register-forwarded": interpreter.registerForwarded(step[0])
        case "unregister": interpreter.unregister(step[0])
        case "add": interpreter.append(step[0])
        case "insert": interpreter.insert(step[0])
        case "fill": for _ in 0..<(Int(step[1]) ?? 0) { interpreter.append(step[0]) }
        case "frame": while let action = interpreter.nextAction() { perform(action) }
        case "now": if let action = interpreter.execute(step[0]) { perform(action) }
        case "defer": interpreter.deferWaitingCommands()
        case "restore": interpreter.restoreDeferredCommands()
        case "file": files[step[0]] = step[1]
        case "early":
            launch = try LaunchArguments(step.arguments)
            interpreter.append(launch.settings)
        case "late":
            launch = try LaunchArguments(step.arguments)
            interpreter.append(launch.commands)
            trace.add("late", launch.commands.isEmpty ? "0" : "1")
        default: return false
        }
        return true
    }

    /// Runs a step that changes console variables.
    ///
    /// - Parameter step: The step.
    /// - Returns: Whether the step was one of these.
    mutating func runVariableStep(_ step: TraceScript.Step) -> Bool {
        let flags = ConsoleVariable.Flags(rawValue: UInt8(step[2]) ?? 0)
        switch step.word {
        case "get": interpreter.variables.register(step[0], default: step[1], flags: flags)
        case "set": interpreter.variables.set(step[0], to: step[1])
        case "force": interpreter.variables.forceSet(step[0], to: step[1])
        case "full": interpreter.variables.replace(step[0], with: step[1], flags: flags)
        case "number": interpreter.variables.set(step[0], to: Float(Double(cText: step[1])))
        case "server": interpreter.variables.isServerRunning = step[0] != "0"
        case "latched": interpreter.variables.applyLatchedValues()
        case "sent": interpreter.variables.isUserInfoModified = false
        case "seen":
            for variable in interpreter.variables.all { interpreter.variables.takeModification(of: variable.name) }
        default: return false
        }
        return true
    }

    /// Runs a step that asks for something.
    ///
    /// - Parameter step: The step.
    /// - Returns: Whether the step was one of these.
    mutating func runQuery(_ step: TraceScript.Step) -> Bool {
        switch step.word {
        case "exists": trace.add("exists", interpreter.hasCommand(step[0]) ? "1" : "0")
        case "tokenize": record(CommandLine(step[0]))
        case "complete": trace.add("completion", interpreter.commandCompletion(for: step[0]) ?? "-")
        case "complete-variable": trace.add("completion", interpreter.variables.completion(for: step[0]) ?? "-")
        case "userinfo":
            trace.add("info", interpreter.variables.infoString(of: .userInfo).text)
            trace.add("userinfo modified", interpreter.variables.isUserInfoModified ? "1" : "0")
        case "serverinfo": trace.add("info", interpreter.variables.infoString(of: .serverInfo).text)
        case "dump":
            for variable in interpreter.variables.all {
                let digits = String(variable.value.bitPattern, radix: 16)
                let bits = String(repeating: "0", count: 8 - digits.count) + digits
                trace.add(
                    "variable",
                    "\(variable.name)=\(variable.text) latched=\(variable.latchedText ?? "-") "
                        + "flags=\(variable.flags.rawValue) modified=\(variable.isModified ? 1 : 0) value=\(bits)")
            }
        default: return false
        }
        return true
    }
}

@Suite("Commands and variables against the reference")
struct CommandTraceTests {
    @Test(
        "T1.1, T1.2: the traces of id's cmd.c and cvar.c", .tags(.parity),
        arguments: ["commands", "variables", "exec"])
    func trace(script: String) throws {
        var runner = CommandTraceRunner()
        #expect(try runner.run(script) == nil)
    }
}
