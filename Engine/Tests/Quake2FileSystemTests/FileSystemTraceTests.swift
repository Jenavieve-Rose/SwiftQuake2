// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport
import Testing

/// Runs the scripts of `files_verb.c` on the port, and records what happens as the reference does.
private struct FileSystemTraceRunner {
    /// The places a file can be in, from the first that is searched last. `files_verb.c` has the same list.
    static let places = [
        "cd/baseq2", "cd/baseq2/pak0.pak", "cd/baseq2/pak9.pak", "baseq2", "baseq2/pak0.pak", "baseq2/pak1.pak",
        "cd/mod", "cd/mod/pak3.pak", "mod", "mod/pak0.pak",
    ]

    /// The current folder of the reference, which holds everything that the script makes.
    let folder: TemporaryFolder

    /// The port's commands and variables.
    var interpreter = CommandInterpreter<FileSystemCommand>()

    /// The port's file system, once the script has started it.
    var files: GameFileSystem

    /// What has happened.
    var trace = Trace()

    /// Creates a runner over an empty folder.
    ///
    /// - Throws: An error if the folder can't be made.
    init() throws {
        folder = try TemporaryFolder()
        files = try GameFileSystem(GameFolders(data: folder.url))
        for command in FileSystemCommand.allCases { interpreter.register(command.rawValue, handler: command) }
    }

    /// Runs a whole script.
    ///
    /// - Parameter name: The script's name without its extension.
    /// - Returns: The first difference from the reference, or `nil` if there is none.
    /// - Throws: An error if a file can't be read or written.
    mutating func run(_ name: String) throws -> String? {
        for step in try TraceScript(named: "\(name).script").steps {
            trace.begin(step)
            guard try runMakingStep(step) || runSystemStep(step) || runQuery(step) else {
                Issue.record("unknown step \(step.word)")
                continue
            }
            printOutput()
        }
        return try trace.difference(from: Fixture(named: "reference-\(name).tsv"))
    }

    /// Adds what the port has printed to the trace.
    private mutating func printOutput() {
        trace.print(interpreter.takeOutput() + files.takeOutput())
    }

    /// Runs a step that makes files.
    ///
    /// - Parameter step: The step.
    /// - Returns: Whether the step was one of these.
    /// - Throws: An error if a file can't be written.
    private func runMakingStep(_ step: TraceScript.Step) throws -> Bool {
        switch step.word {
        case "loose": try folder.write(step[1].latin1Bytes, to: step[0])
        case "archive":
            var builder = PAKBuilder()
            for index in stride(from: 1, to: step.arguments.count, by: 2) { builder.add(step[index], step[index + 1]) }
            try folder.write(builder.bytes, to: step[0])
        case "everywhere":
            for (place, path) in Self.places.enumerated() {
                let letter = String(latin1: [UInt8(ascii: "a") + UInt8(place)])
                let names = (0..<1 << Self.places.count).filter { $0 >> place & 1 == 1 }.map { "every/\($0).txt" }
                if path.hasSuffix(".pak") {
                    var builder = PAKBuilder()
                    for name in names { builder.add(name, letter) }
                    try folder.write(builder.bytes, to: path)
                } else {
                    for name in names { try folder.write(letter, to: "\(path)/\(name)") }
                }
            }
        default: return false
        }
        return true
    }

    /// Runs a step that starts the file system or gives commands.
    ///
    /// - Parameter step: The step.
    /// - Returns: Whether the step was one of these.
    /// - Throws: `EngineError` if a game can't be mounted.
    private mutating func runSystemStep(_ step: TraceScript.Step) throws -> Bool {
        switch step.word {
        case "start":
            // Until the engine has started there is no variable `dedicated`; the script changes it once, at its end.
            interpreter.variables.replace("game", with: step[1], flags: [.latch, .serverInfo])
            let disc = step[0].isEmpty ? nil : DataFolder(folder.location(step[0]), label: step[0])
            files = try GameFileSystem(
                GameFolders(data: DataFolder(folder.url, label: "."), disc: disc), interpreter: &interpreter)
        case "command": if let action = interpreter.execute(step[0]) { try perform(action) }
        case "frame": while let action = interpreter.nextAction() { try perform(action) }
        case "autoexec": files.runAutoexec(in: &interpreter)
        default: return false
        }
        return true
    }

    /// Does what an action asks for.
    ///
    /// - Parameter action: The action.
    /// - Throws: `EngineError` if a game can't be mounted or a file can't be read.
    private mutating func perform(_ action: CommandAction<FileSystemCommand>) throws {
        printOutput()
        switch action {
        case .run(let command, let line): files.run(command, line)
        case .changeGameFolder(let name): try files.changeGame(to: name, interpreter: &interpreter)
        case .loadScript(let name):
            trace.print(files.lookupMessage(for: name))
            interpreter.runScript(named: name, contents: try files.file(named: name)?.contents())
        case .forwardToServer(let line): trace.print("Unknown command \"\(line.name)\"\n")
        }
        printOutput()
    }

    /// Runs a step that asks for something.
    ///
    /// - Parameter step: The step.
    /// - Returns: Whether the step was one of these.
    /// - Throws: `EngineError` if a file can't be read.
    private mutating func runQuery(_ step: TraceScript.Step) throws -> Bool {
        switch step.word {
        case "load":
            trace.print(files.lookupMessage(for: step[0]))
            if let file = files.file(named: step[0]) {
                trace.add("contents", String(latin1: try file.contents()))
            } else {
                trace.add("missing", step[0])
            }
        case "winners":
            let winners = try (0..<1 << Self.places.count).map { set in
                try files.file(named: "every/\(set).txt").map { String(latin1: try $0.contents()) } ?? "-"
            }
            trace.add("winners", winners.joined())
        case "game-folder": trace.add("folder", "./" + files.game.folderName)
        case "variable": trace.add("value", interpreter.variables[step[0]]?.text ?? "")
        case "match": trace.add("match", FilePattern(step[0]).matches(step[1]) ? "1" : "0")
        case "list":
            let kind: FolderListing.Kind = step[1] != "0" ? .folders : step[2] != "0" ? .files : .everything
            let listing = files.listings(matching: String(step[0].trimmingPrefix("./baseq2/")), kind: kind)?.first
            let names = listing?.names ?? []
            trace.add("count", String(names.count))
            for name in names { trace.add("file", (listing?.label ?? "") + "/" + name) }
        default: return false
        }
        return true
    }
}

@Suite("The file system against the reference")
struct FileSystemTraceTests {
    @Test("T2.2: the traces of id's files.c and glob.c", .tags(.parity), arguments: ["search", "patterns"])
    func trace(script: String) throws {
        var runner = try FileSystemTraceRunner()
        let difference = try runner.run(script)
        #expect(difference == nil)
    }
}
