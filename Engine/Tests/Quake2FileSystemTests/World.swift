// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Commands
import Quake2FileSystem
import Quake2Foundation
import Quake2TestSupport

/// A data folder, a write folder and a file system over them, for one test.
struct World {
    /// The folder that holds `data`, `write` and `outside`.
    let folder: TemporaryFolder

    /// The console, whose commands have no other owner.
    var interpreter = CommandInterpreter<FileSystemCommand>()

    /// The file system.
    var files: GameFileSystem

    /// Makes the folders and starts the file system.
    ///
    /// - Parameters:
    ///   - contents: The text of each file by its path.
    ///   - game: The value of the variable `game` at the start.
    /// - Throws: An error if a file can't be written or the file system doesn't start.
    init(_ contents: [String: String] = [:], game: String = "") throws {
        folder = try TemporaryFolder()
        for (path, text) in contents { try folder.write(text, to: path) }
        try FileManager.default.createDirectory(at: folder.location("data"), withIntermediateDirectories: true)
        interpreter.variables.register("game", default: game, flags: [.latch, .serverInfo])
        for command in FileSystemCommand.allCases { interpreter.register(command.rawValue, handler: command) }
        files = try GameFileSystem(
            GameFolders(data: folder.location("data"), writeRoot: folder.location("write")), interpreter: &interpreter)
        _ = files.takeOutput()
    }

    /// Returns a file as text.
    ///
    /// - Parameter name: The file's name.
    /// - Returns: The text, or `nil` if there is no such file.
    /// - Throws: `EngineError` if it can't be read.
    func text(_ name: String) throws -> String? {
        try files.file(named: name).map { String(latin1: try $0.contents()) }
    }

    /// Runs console commands, and the scripts and game changes that they lead to.
    ///
    /// - Parameter commands: The commands.
    /// - Returns: What was printed, without the names of commands that have no owner here.
    /// - Throws: `EngineError` if a game can't be mounted or a script can't be read.
    @discardableResult
    mutating func run(_ commands: String) throws -> String {
        var printed = ""
        interpreter.append(commands + "\n")
        while let action = interpreter.nextAction() {
            printed += interpreter.takeOutput()
            switch action {
            case .run(let command, let line): files.run(command, line)
            case .changeGameFolder(let name): try files.changeGame(to: name, interpreter: &interpreter)
            case .loadScript(let name):
                interpreter.runScript(named: name, contents: try files.file(named: name)?.contents())
            case .forwardToServer(let line): printed += "[\(line.name)]"
            }
            printed += files.takeOutput()
        }
        return printed + interpreter.takeOutput()
    }
}
