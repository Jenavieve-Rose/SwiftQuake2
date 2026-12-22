// SPDX-License-Identifier: GPL-2.0-or-later
// The command functions of id's qcommon/cmd.c.
import Quake2Foundation

/// The length at which an alias's name is too long (`MAX_ALIAS_NAME` of `cmd.c`).
private let maximumAliasNameLength = 32

extension CommandInterpreter {
    /// Runs one of the interpreter's own commands.
    ///
    /// - Parameters:
    ///   - command: The command.
    ///   - line: Its arguments.
    /// - Returns: What the owner has to do, if anything.
    mutating func run(_ command: BuiltInCommand, _ line: CommandLine) -> CommandAction<Handler>? {
        switch command {
        case .cmdlist:
            let names = registry.names
            output += names.map { $0 + "\n" }.joined() + "\(names.count) commands\n"
        case .exec:
            guard line.arguments.count == 2 else {
                output += "exec <filename> : execute a script file\n"
                return nil
            }
            return allowsExpansion() ? .loadScript(line[1]) : nil
        case .echo: output += line.arguments.dropFirst().map { $0 + " " }.joined() + "\n"
        case .alias: makeAlias(line)
        case .wait: isWaiting = true
        case .set: variables.runSet(line)
        case .cvarlist: output += variables.listing
        }
        return nil
    }

    /// Lists the aliases, or makes one (`Cmd_Alias_f`).
    ///
    /// - Parameter line: The command `alias` with its arguments.
    private mutating func makeAlias(_ line: CommandLine) {
        guard line.arguments.count > 1 else {
            let list = aliases.reversed().map { "\($0.name) : \($0.text)\n" }.joined()
            output += "Current alias commands:\n" + list
            return
        }
        guard line[1].utf8.count < maximumAliasNameLength else {
            output += "Alias name is too long\n"
            return
        }
        let text = line.joinedArguments(from: 2) + "\n"
        if let index = aliases.firstIndex(where: { $0.name == line[1] }) {
            aliases[index].text = text
        } else {
            aliases.append((line[1], text))
        }
    }
}
