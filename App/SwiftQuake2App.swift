// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import SwiftUI

/// The SwiftQuake2 app.
///
/// For now it opens one window that names the version of *Quake II* the engine targets. The game's own view
/// takes the window's place in Phase 16 of the design doc, and the launcher in Phase 18.
@main
struct SwiftQuake2App: App {
    /// The app's only window.
    var body: some Scene {
        Window("SwiftQuake2", id: "main") {
            TargetView()
        }
        .windowResizability(.contentSize)
    }
}

/// A placeholder that shows what the engine targets.
struct TargetView: View {
    /// The app's name above the behaviour target.
    var body: some View {
        VStack(spacing: 8) {
            Text("SwiftQuake2")
                .font(.largeTitle)
            Text(BehaviourTarget.summary)
                .foregroundStyle(.secondary)
        }
        .padding(48)
    }
}

#Preview {
    TargetView()
}
