// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Assets
import Quake2FileSystem
import Quake2Foundation

/// The command `q2tool assets`: a census, a description or a copy of the game's files.
///
/// ```sh
/// q2tool assets census --data ~/Quake2
/// q2tool assets inspect --data ~/Quake2 --game xatrix maps/xswamp.bsp
/// q2tool assets extract --data ~/Quake2 --output ~/Desktop/pictures pics/
/// ```
struct AssetsCommand {
    /// How the command is used, for a line that it doesn't understand.
    static let usage = """
        usage: q2tool assets census  --data <folder> [--game <name>]
               q2tool assets inspect --data <folder> [--game <name>] <file>...
               q2tool assets extract --data <folder> [--game <name>] --output <folder> <start of the names>...
        """

    /// What to do: `census`, `inspect` or `extract`.
    private let action: String

    /// The options by name, without their dashes.
    private let options: [String: String]

    /// The names of files, or how they start.
    private let names: [String]

    /// Reads the command line.
    ///
    /// - Parameter arguments: The words after `assets`.
    init?(_ arguments: [String]) {
        guard let action = arguments.first, ["census", "inspect", "extract"].contains(action) else { return nil }
        var options: [String: String] = [:]
        var names: [String] = []
        var rest = arguments.dropFirst()
        while let word = rest.popFirst() {
            if word.hasPrefix("--") {
                guard ["--data", "--game", "--output"].contains(word), let value = rest.popFirst() else { return nil }
                options[String(word.dropFirst(2))] = value
            } else {
                names.append(word)
            }
        }
        guard options["data"] != nil, action == "census" || !names.isEmpty else { return nil }
        guard action != "extract" || options["output"] != nil else { return nil }
        (self.action, self.options, self.names) = (action, options, names)
    }

    /// Does what the command says, and prints the result.
    ///
    /// - Returns: `false` if a file is damaged or missing.
    /// - Throws: An error if the game can't be opened or a file can't be written.
    func run() async throws -> Bool {
        let data = URL(filePath: options["data"] ?? "", directoryHint: .isDirectory)
        guard let game = GameFolder(options["game"] ?? "") else {
            print("There can't be a game \(options["game"] ?? "").")
            return false
        }
        let inspector = AssetInspector(files: try GameFileSystem(GameFolders(data: data), game: game))
        switch action {
        case "census":
            let census = await inspector.census(execution: .parallel)
            print(census.text)
            return census.faults.isEmpty
        case "inspect":
            for name in names { print(inspector.description(of: name)) }
            return true
        default:
            let output = URL(filePath: options["output"] ?? "", directoryHint: .isDirectory)
            let location = try WritableLocation(output, dataFolders: [data])
            var count = 0
            for name in names { count += try inspector.extract(startingWith: name, to: location).count }
            print("\(count) files copied")
            return count > 0
        }
    }
}
