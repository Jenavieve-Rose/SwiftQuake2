// SPDX-License-Identifier: GPL-2.0-or-later
// Values from id's qcommon/qcommon.h.

/// The release of *Quake II* whose behaviour the port reproduces.
///
/// id's GPL source defines what is correct. These constants name the version it was released as and the
/// network protocol it speaks, so that the app, `q2tool` and the tests describe the target in the same words.
///
/// ```swift
/// print(BehaviourTarget.summary)  // Quake II 3.19, protocol 34
/// ```
public enum BehaviourTarget {
    /// The game's name as players know it.
    public static let gameName = "Quake II"

    /// The version id's source gives itself (`VERSION`).
    public static let version = "3.19"

    /// The network protocol that clients and servers of this version speak (`PROTOCOL_VERSION`).
    ///
    /// A live connection must use it. Some retail demos were recorded with protocols 26 and 32.
    public static let networkProtocol = 34

    /// The name, version and protocol in one line, for banners and logs.
    public static let summary = "\(gameName) \(version), protocol \(networkProtocol)"
}
