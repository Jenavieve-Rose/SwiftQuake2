// SPDX-License-Identifier: GPL-2.0-or-later
// What hurt_touch of id's game/g_trigger.c needs to hurt everyone at once (bug B-7.6).

/// One time that a place hurts all who are in it.
///
/// ```swift
/// var pulse = HurtPulse(time: level.time)
/// pulse.victims.append(engine.reference(to: player))
/// ```
public struct HurtPulse: Sendable, Hashable, Codable {
    /// The level's time when it went off.
    public let time: Float

    /// Those whom it has hurt, each only once.
    public var victims: [EntityReference] = []

    /// Creates a pulse that has hurt nobody yet.
    ///
    /// - Parameter time: The level's time.
    public init(time: Float) {
        self.time = time
    }
}
