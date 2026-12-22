// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Quake2TestSupport
import Testing

/// Runs `keys.script` on the port, and records what happens as `refkeys.c` does.
private struct KeyboardTraceRunner {
    /// The commands that `refkeys.c` registers.
    enum Handler {
        /// One of the keyboard's own commands.
        case keyboard(KeyCommand)

        /// A command that does nothing.
        case unused
    }

    /// The commands and variables that completion looks through.
    var interpreter = CommandInterpreter<Handler>()

    /// The port's keyboard.
    var keyboard = Keyboard()

    /// What has happened.
    var trace = Trace()

    /// What the client tells the keyboard.
    var context = KeyboardContext()

    /// What a paste gives.
    var clipboard = ""

    /// How far the console is scrolled back, in lines below zero.
    var scroll = 0

    /// Creates the runner with the reference's commands and its one variable.
    init() {
        for name in ["+attack", "+use", "say", "screenshot", "sizeup"] { interpreter.register(name, handler: .unused) }
        interpreter.variables.register("sensitivity", default: "3", flags: [])
        for command in KeyCommand.allCases { interpreter.register(command.rawValue, handler: .keyboard(command)) }
        context.connection = .disconnected
    }

    /// Runs the whole script.
    ///
    /// - Returns: The first difference from the reference, or `nil` if there is none.
    /// - Throws: An error if a file can't be read.
    mutating func run() throws -> String? {
        for step in try TraceScript(named: "keys.script").steps {
            trace.begin(step)
            if !runKeyStep(step), !runSetting(step) { Issue.record("unknown step \(step.word)") }
        }
        return try trace.difference(from: Fixture(named: "reference-keys.tsv"))
    }

    /// Does what the keyboard asks for, and then records its state.
    ///
    /// - Parameter actions: What the keyboard asked for.
    mutating func perform(_ actions: [KeyboardAction]) {
        var commands = ""
        for action in actions {
            switch action {
            case .execute(let text): commands += text
            case .print(let text): trace.print(text)
            case .toggleConsole: trace.add("client", "toggle console")
            case .openMainMenu: trace.add("client", "main menu")
            case .updateScreen: trace.add("client", "update screen")
            case .menuKey(let key): trace.add("menu key", String(key.rawValue))
            case .paste: keyboard.paste(clipboard)
            case .complete(let text): keyboard.complete(with: interpreter.completion(for: text))
            case .scroll(.back(let lines)): scroll -= lines
            case .scroll(.forward(let lines)): scroll = min(0, scroll + lines)
            case .scroll(.oldest): scroll = -400 + 10
            case .scroll(.newest): scroll = 0
            }
        }
        if !commands.isEmpty { trace.add("buffer", commands) }
        if keyboard.destination == .console { trace.add("line", "]" + keyboard.console.text) }
        if keyboard.destination == .message { trace.add("chat", keyboard.chat.text) }
    }

    /// Runs a step that sends keys.
    ///
    /// - Parameter step: The step.
    /// - Returns: Whether the step was one of these.
    mutating func runKeyStep(_ step: TraceScript.Step) -> Bool {
        let key = KeyCode(rawValue: UInt8(step[0]) ?? 0)
        let time = UInt32(step[1]) ?? 0
        switch step.word {
        case "down": perform(keyboard.handle(key, isDown: true, time: time, context: context))
        case "up": perform(keyboard.handle(key, isDown: false, time: time, context: context))
        case "press":
            var actions: [KeyboardAction] = []
            for byte in step[0].latin1Bytes {
                for isDown in [true, false] {
                    actions += keyboard.handle(KeyCode(rawValue: byte), isDown: isDown, time: 0, context: context)
                }
            }
            perform(actions)
        case "release-all": perform(keyboard.releaseAll(context: context))
        case "any": trace.add("any key down", String(keyboard.heldKeyCount))
        default: return false
        }
        return true
    }

    /// Runs a step that changes a setting or asks for something.
    ///
    /// - Parameter step: The step.
    /// - Returns: Whether the step was one of these.
    mutating func runSetting(_ step: TraceScript.Step) -> Bool {
        let destinations = ["game": KeyDestination.game, "console": .console, "message": .message, "menu": .menu]
        switch step.word {
        case "run":
            if case .run(.keyboard(let command), let line)? = interpreter.execute(step[0]) {
                trace.print(keyboard.bindings.perform(command, line))
            }
        case "destination": keyboard.destination = destinations[step[0]] ?? .game
        case "connected": context.connection = step[0] == "1" ? .active : .disconnected
        case "demo-loop": context.isDemoLoop = step[0] == "1"
        case "layouts": context.showsLayout = step[0] == "1"
        case "team-chat": keyboard.isTeamChat = step[0] == "1"
        case "clipboard": clipboard = step[0]
        case "where":
            let name = destinations.first { $0.value == keyboard.destination }?.key ?? ""
            trace.add("where", "\(name) \(scroll)")
        case "number": trace.add("key", KeyCode(name: step[0]).map { String($0.rawValue) } ?? "-1")
        case "name": trace.add("key", UInt8(step[0]).map { KeyCode(rawValue: $0).name } ?? "<KEY NOT FOUND>")
        case "write":
            for line in keyboard.bindings.configurationText.split(separator: "\n") { trace.add("written", line + "\n") }
        default: return false
        }
        return true
    }
}

@Suite("Keyboard against the reference")
struct KeyboardTraceTests {
    @Test("T1.7: bindings, key events, history and completion are those of id's keys.c", .tags(.parity))
    func trace() throws {
        var runner = KeyboardTraceRunner()
        #expect(try runner.run() == nil)
    }
}
