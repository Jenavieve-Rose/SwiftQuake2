// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import Quake2Foundation

/// The command-line tool for work without a window: inspection, a dedicated server and demo replay.
///
/// `assets` is its one command so far. Run without arguments it prints which version of *Quake II* the engine targets,
/// which `Scripts/verify.sh` checks.
///
/// ```sh
/// swift run --package-path Engine q2tool
/// ```
@main
struct Q2Tool {
    /// Runs the command, or prints the banner if there is none.
    static func main() async {
        let arguments = CommandLine.arguments.dropFirst()
        guard let command = arguments.first else {
            print("SwiftQuake2 (behaviour target \(BehaviourTarget.summary))")
            return
        }
        guard command == "assets", let assets = AssetsCommand(Array(arguments.dropFirst())) else {
            print(AssetsCommand.usage)
            exit(EXIT_FAILURE)
        }
        do {
            guard try await assets.run() else { exit(EXIT_FAILURE) }
        } catch {
            print("q2tool: \(error)")
            exit(EXIT_FAILURE)
        }
    }
}
