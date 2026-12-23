// SPDX-License-Identifier: GPL-2.0-or-later
// ServerCommand and the functions of its commands in id's game/g_svcmds.c.
import Quake2Commands
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Carries out the command `sv` of the server's console (`ServerCommand`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    mutating func runServerCommand(in engine: inout some GameEngine) {
        let line = engine.commandLine
        switch line[1].lowercasedASCII {
        case "test": tell("Svcmd_Test_f()\n", in: &engine)
        case "addip": addAddress(line, in: &engine)
        case "removeip": removeAddress(line, in: &engine)
        case "listip":
            tell("Filter list:\n", in: &engine)
            for filter in addressFilters.filters {
                let numbers = (0..<4).map { Int32(filter.numbers[$0]).padded(to: 3) }
                tell(numbers.joined(separator: ".") + "\n", in: &engine)
            }
        case "writeip": writeAddresses(in: &engine)
        default: tell("Unknown server command \"\(line[1])\"\n", in: &engine)
        }
    }

    /// Writes a line to the server's console.
    ///
    /// - Parameters:
    ///   - text: The line, with its end.
    ///   - engine: What the game can ask of the server.
    private func tell(_ text: String, in engine: inout some GameEngine) {
        engine.print(text, to: nil, level: .high)
    }

    /// Reads the address of a command, or tells the operator what is wrong with it.
    ///
    /// - Parameters:
    ///   - line: The command.
    ///   - usage: How the command is written.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The filter, or `nil`.
    private func filter(
        from line: CommandLine, usage: String, in engine: inout some GameEngine
    ) -> AddressFilter? {
        guard line.arguments.count >= 3 else {
            tell("Usage:  \(usage) <ip-mask>\n", in: &engine)
            return nil
        }
        guard let filter = AddressFilter(line[2]) else {
            tell("Bad filter address: \(line[2])\n", in: &engine)
            return nil
        }
        return filter
    }

    /// Lists an address (`SVCmd_AddIP_f`).
    ///
    /// - Parameters:
    ///   - line: The command.
    ///   - engine: What the game can ask of the server.
    private mutating func addAddress(_ line: CommandLine, in engine: inout some GameEngine) {
        guard let filter = filter(from: line, usage: "addip", in: &engine) else { return }
        if !addressFilters.add(filter) { tell("IP filter list is full\n", in: &engine) }
    }

    /// Takes an address from the list (`SVCmd_RemoveIP_f`).
    ///
    /// - Parameters:
    ///   - line: The command.
    ///   - engine: What the game can ask of the server.
    private mutating func removeAddress(_ line: CommandLine, in engine: inout some GameEngine) {
        guard let filter = filter(from: line, usage: "sv removeip", in: &engine) else { return }
        let isRemoved = addressFilters.remove(filter)
        tell(isRemoved ? "Removed.\n" : "Didn't find \(line[2]).\n", in: &engine)
    }

    /// Writes the list as commands to `listip.cfg`, which the operator can run later (`SVCmd_WriteIP_f`).
    ///
    /// - Parameter engine: What the game can ask of the server.
    private func writeAddresses(in engine: inout some GameEngine) {
        let folder = engine.variables["game"]?.text ?? ""
        tell("Writing \(folder.isEmpty ? "baseq2" : folder)/listip.cfg.\n", in: &engine)
        let bans = Int32(truncatingLikeX86: Double(engine.value(of: "filterban")))
        let lines = ["set filterban \(bans)"] + addressFilters.filters.map { "sv addip \($0.text)" }
        engine.saveAddressList(lines.joined(separator: "\n") + "\n")
    }
}
