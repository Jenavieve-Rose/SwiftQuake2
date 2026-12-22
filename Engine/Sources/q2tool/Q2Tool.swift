// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation

/// The command-line tool for work without a window: inspection, a dedicated server and demo replay.
///
/// It has no commands yet. Run without arguments it prints which version of *Quake II* the engine targets,
/// which `Scripts/verify.sh` checks.
///
/// ```sh
/// swift run --package-path Engine q2tool
/// ```
@main
struct Q2Tool {
    /// Prints the banner.
    static func main() {
        print("SwiftQuake2 (behaviour target \(BehaviourTarget.summary))")
    }
}
