// SPDX-License-Identifier: GPL-2.0-or-later
// Cvar_Command, Cvar_Set_f, Cvar_List_f and Cvar_WriteVariables of id's qcommon/cvar.c.

extension ConsoleVariables {
    /// Shows or sets a variable whose name was typed as a command (`Cvar_Command`).
    ///
    /// - Parameter line: The command.
    /// - Returns: `false` if no variable has that name.
    mutating func handle(_ line: CommandLine) -> Bool {
        guard let variable = self[line.name] else { return false }
        if line.arguments.count == 1 {
            print("\"\(variable.name)\" is \"\(variable.text)\"\n")
        } else {
            set(variable.name, to: line[1])
        }
        return true
    }

    /// Runs the command `set` (`Cvar_Set_f`).
    ///
    /// With `u` or `s` the variable also joins the userinfo or the serverinfo and loses its other rules. A
    /// protected or latched variable keeps its rules and is treated as by a plain `set` (bug B-1.9).
    ///
    /// - Parameter line: The command `set` with its arguments.
    mutating func runSet(_ line: CommandLine) {
        guard (3...4).contains(line.arguments.count) else {
            print("usage: set <variable> <value> [u / s]\n")
            return
        }
        let flags: ConsoleVariable.Flags
        switch line.arguments.dropFirst(3).first {
        case nil:
            set(line[1], to: line[2])
            return
        case "u": flags = .userInfo
        case "s": flags = .serverInfo
        default:
            print("flags can only be 'u' or 's'\n")
            return
        }
        if let old = self[line[1]]?.flags, !old.isDisjoint(with: [.writeProtected, .latch]) {
            set(line[1], to: line[2])
        } else {
            replace(line[1], with: line[2], flags: flags)
        }
    }

    /// The variables with their rules, as the command `cvarlist` prints them (`Cvar_List_f`).
    ///
    /// - Complexity: O(*n*), where *n* is the number of variables.
    var listing: String {
        let lines = all.map { variable in
            let flags = variable.flags
            let marks = [
                flags.contains(.archive) ? "*" : " ",
                flags.contains(.userInfo) ? "U" : " ",
                flags.contains(.serverInfo) ? "S" : " ",
                flags.contains(.writeProtected) ? "-" : flags.contains(.latch) ? "L" : " ",
            ].joined()
            return "\(marks) \(variable.name) \"\(variable.text)\"\n"
        }
        return lines.joined() + "\(lines.count) cvars\n"
    }

    /// The commands that bring the archived variables back, for the configuration file (`Cvar_WriteVariables`).
    ///
    /// - Complexity: O(*n*), where *n* is the number of variables.
    public var configurationText: String {
        all.filter { $0.flags.contains(.archive) }.map { "set \($0.name) \"\($0.text)\"\n" }.joined()
    }
}
