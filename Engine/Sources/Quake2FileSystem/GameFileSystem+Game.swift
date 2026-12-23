// SPDX-License-Identifier: GPL-2.0-or-later
// FS_SetGamedir and FS_ExecAutoexec of id's qcommon/files.c.
public import Quake2Commands
public import Quake2Foundation

extension GameFileSystem {
    /// What is printed for a game that is a path.
    static let refusedGameMessage = "Gamedir should be a single filename, not a path\n"

    /// The script that runs when a game starts, if the game's folder has it.
    private static let autoexecName = "autoexec.cfg"

    /// Changes the game (`FS_SetGamedir`), for `CommandAction.changeGameFolder`.
    ///
    /// The archives and folders of the old game close and those of the new one open. Pictures and sounds then have to
    /// be loaded again, for which the commands are added, and the new game's `autoexec.cfg` runs.
    ///
    /// - Parameters:
    ///   - name: The game's folder, or an empty string for the base game. A path is refused, and nothing changes.
    ///   - interpreter: The console, which gets the commands and the new values of `game` and `gamedir`.
    /// - Throws: `EngineError.fatal` if an archive is damaged, with its name.
    public mutating func changeGame<Handler>(
        to name: String, interpreter: inout CommandInterpreter<Handler>
    ) throws(EngineError) {
        guard let newGame = GameFolder(name) else {
            output += Self.refusedGameMessage
            // id's code left the refused name in `game`, which a server tells everyone (bug B-2.8).
            setGameVariables(in: &interpreter.variables)
            return
        }
        try select(newGame)
        if interpreter.variables["dedicated"]?.value ?? 0 == 0 { interpreter.append("vid_restart\nsnd_restart\n") }
        setGameVariables(in: &interpreter.variables)
        runAutoexec(in: &interpreter)
    }

    /// Adds the command that runs `autoexec.cfg`, if the folder of the current game has it (`FS_ExecAutoexec`).
    ///
    /// - Parameter interpreter: The console.
    public func runAutoexec<Handler>(in interpreter: inout CommandInterpreter<Handler>) {
        let places = [folders.data, folders.writable?.folder].compactMap { $0 }
        if places.contains(where: { $0.location(of: [game.folderName, Self.autoexecName]).regularFileSize != nil }) {
            interpreter.append("exec \(Self.autoexecName)\n")
        }
    }

    /// Gives the variables `gamedir` and `game` the name of the current game.
    ///
    /// - Parameter variables: The console variables.
    func setGameVariables(in variables: inout ConsoleVariables) {
        variables.replace("gamedir", with: game.variableText, flags: [.serverInfo, .writeProtected])
        variables.replace("game", with: game.variableText, flags: [.latch, .serverInfo])
    }
}
