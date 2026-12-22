// SPDX-License-Identifier: GPL-2.0-or-later
// Cbuf_Execute, Cmd_ExecuteString and the command functions of id's qcommon/cmd.c.
import Quake2Foundation

/// What the owner of a ``CommandInterpreter`` has to do for a command.
///
/// The interpreter never calls out. It hands over one action at a time and goes on when it is asked for the next, so
/// each command has finished before another starts, as in id's code.
public enum CommandAction<Handler: Sendable>: Sendable {
    /// Run a command that the owner registered.
    case run(Handler, CommandLine)

    /// Load a script file, and pass its contents to ``CommandInterpreter/runScript(named:contents:)``.
    case loadScript(String)

    /// Send a command to the server, or say that it is unknown if there is no connection.
    case forwardToServer(CommandLine)

    /// Change the game's folder, because the variable `game` was set with no server running.
    case changeGameFolder(String)
}

/// The console's language: the waiting commands, the aliases, the commands and the console variables.
///
/// The type of the handlers is the owner's choice. An enumeration keeps every command typed: its cases say what can
/// run, and a `switch` runs it.
///
/// ```swift
/// var interpreter = CommandInterpreter<HostCommand>()
/// interpreter.register("quit", handler: .quit)
/// interpreter.append("exec default.cfg\n")
/// while let action = interpreter.nextAction() { perform(action) }
/// print(interpreter.takeOutput())
/// ```
public struct CommandInterpreter<Handler: Sendable>: Sendable {
    /// The number of aliases in one frame that means an alias runs itself (`ALIAS_LOOP_COUNT`).
    static var aliasLoopCount: Int { 16 }

    /// The largest number of aliases and scripts that run in one frame.
    ///
    /// id's code has no such limit: past the 16th alias nothing stopped another loop (bug B-1.17).
    static var maximumExpansionCount: Int { 1024 }

    /// The console variables.
    public var variables = ConsoleVariables()

    /// The commands that wait.
    var buffer = CommandBuffer()

    /// The commands by name.
    var registry = CommandRegistry<Handler>()

    /// The aliases in the order in which they were made.
    ///
    /// The text of each ends with a new line.
    var aliases: [(name: String, text: String)] = []

    /// What the interpreter has printed since the owner last asked.
    var output = ""

    /// How many aliases have run in this frame.
    var aliasCount = 0

    /// How many aliases and scripts have run in this frame.
    private var expansionCount = 0

    /// A Boolean value that indicates whether `wait` has ended the frame.
    var isWaiting = false

    /// A Boolean value that indicates whether the frame's commands are running.
    private var isFrameActive = false

    /// Creates an interpreter with the commands that id's `Cmd_Init` and `Cvar_Init` add.
    public init() {
        for command in BuiltInCommand.allCases { _ = registry.add(command.rawValue, .builtIn(command)) }
    }

    /// Takes the text that the interpreter and the variables have printed.
    ///
    /// - Returns: The text with its line ends, or an empty string.
    public mutating func takeOutput() -> String {
        output += variables.takeOutput()
        defer { output = "" }
        return output
    }

    // MARK: Waiting commands

    /// Adds commands behind those that wait (`Cbuf_AddText`).
    ///
    /// A text that doesn't fit is left out, with a message.
    ///
    /// - Parameter text: The commands, with the new line that ends the last.
    public mutating func append(_ text: String) {
        do throws(CommandBufferError) { try buffer.append(text) } catch { output += error.message }
    }

    /// Adds commands in front of those that wait (`Cbuf_InsertText`).
    ///
    /// A text that doesn't fit is left out, with a message.
    ///
    /// - Parameter text: The commands, with the new line that ends the last.
    public mutating func insert(_ text: String) {
        do throws(CommandBufferError) { try buffer.insert(text) } catch { output += error.message }
    }

    /// Puts the commands that wait aside until the next map has started (`Cbuf_CopyToDefer`).
    public mutating func deferWaitingCommands() {
        buffer.deferAll()
    }

    /// Brings back the commands that were put aside (`Cbuf_InsertFromDefer`).
    public mutating func restoreDeferredCommands() {
        do throws(CommandBufferError) { try buffer.restoreDeferred() } catch { output += error.message }
    }

    /// Runs a script file in front of the commands that wait (the end of `Cmd_Exec_f`).
    ///
    /// The last line runs by itself even if the file doesn't end with a new line (bug B-1.8).
    ///
    /// - Parameters:
    ///   - name: The file's name.
    ///   - contents: The file, or `nil` if it couldn't be loaded.
    public mutating func runScript(named name: String, contents: [UInt8]?) {
        guard let contents else {
            output += "couldn't exec \(name)\n"
            return
        }
        output += "execing \(name)\n"
        let text = String(latin1Until0: contents)
        insert(text.isEmpty || text.utf8.last == UInt8(ascii: "\n") ? text : text + "\n")
    }

    // MARK: Running

    /// Runs the waiting commands up to the next one that needs the owner (`Cbuf_Execute`).
    ///
    /// Call it until it returns `nil`, once in each frame of the host.
    ///
    /// - Returns: What to do, or `nil` when nothing waits or a `wait` has put the rest off to the next frame.
    public mutating func nextAction() -> CommandAction<Handler>? {
        if !isFrameActive {
            aliasCount = 0
            expansionCount = 0
            isFrameActive = true
        }
        while !isWaiting {
            if let folder = variables.takeGameFolderChange() { return .changeGameFolder(folder) }
            guard let line = buffer.nextLine() else { break }
            if let action = execute(line[...]) { return action }
        }
        isWaiting = false
        isFrameActive = false
        return nil
    }

    /// Runs one command at once, ahead of those that wait (`Cmd_ExecuteString`).
    ///
    /// - Parameter text: The command.
    /// - Returns: What to do, or `nil` if the interpreter has done everything.
    public mutating func execute(_ text: String) -> CommandAction<Handler>? {
        let action = execute(text.latin1Bytes[...])
        return action ?? variables.takeGameFolderChange().map { .changeGameFolder($0) }
    }

    /// Runs one command, after its macros are replaced.
    ///
    /// - Parameter text: The command's bytes.
    /// - Returns: What the owner has to do, if anything.
    private mutating func execute(_ text: ArraySlice<UInt8>) -> CommandAction<Handler>? {
        defer { output += variables.takeOutput() }
        let expanded: [UInt8]
        do throws(MacroExpansionError) {
            expanded = try MacroExpansion.expand(text) { variables.macroValue(named: $0) }
        } catch {
            output += error.message
            return nil
        }
        let line = CommandLine(bytes: expanded[...])
        guard !line.arguments.isEmpty else { return nil }

        switch registry.target(of: line.name) {
        case .builtIn(let command): return run(command, line)
        case .handler(let handler): return .run(handler, line)
        case .server:
            // The whole command goes out; id's code cut or overran a long one here (bug B-1.4).
            let command = CommandLine(forwarding: line, bytes: expanded[...])
            guard case .handler(let handler)? = registry.target(of: command.name) else {
                return .forwardToServer(command)
            }
            return .run(handler, command)
        case nil: break
        }
        if let alias = aliases.last(where: { $0.name.isEqualIgnoringASCIICase(to: line.name) }) {
            runAlias(alias.text)
            return nil
        }
        return variables.handle(line) ? nil : .forwardToServer(line)
    }

    /// Puts the text of an alias in front of the commands that wait, unless too many have run.
    ///
    /// - Parameter text: The alias's text.
    private mutating func runAlias(_ text: String) {
        aliasCount += 1
        if aliasCount == Self.aliasLoopCount {
            output += "ALIAS_LOOP_COUNT\n"
        } else if allowsExpansion() {
            insert(text)
        }
    }

    /// Counts an alias or a script, and returns whether it may still run in this frame.
    ///
    /// - Returns: `false` past the limit. The first one refused gives a message.
    mutating func allowsExpansion() -> Bool {
        expansionCount += 1
        if expansionCount == Self.maximumExpansionCount + 1 {
            output += "Too many aliases and scripts in one frame, the rest are ignored.\n"
        }
        return expansionCount <= Self.maximumExpansionCount
    }
}
