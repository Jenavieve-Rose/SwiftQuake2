// SPDX-License-Identifier: GPL-2.0-or-later

/// Something that the player or the system did, for the host to handle at the start of its next frame.
///
/// id's platform code calls the engine from within the system's own message loop. The port's window hands these
/// over instead, so the engine never runs in the middle of an event.
public enum SystemEvent: Sendable, Hashable {
    /// A key, a mouse button or the wheel went down or up, at a time in milliseconds.
    case key(KeyCode, isDown: Bool, time: UInt32)

    /// The mouse moved by so many counts.
    case mouseMoved(x: Float, y: Float)

    /// The window came to the front, or left it.
    case focusChanged(isActive: Bool)

    /// A line was typed into the terminal of a dedicated server, without its line end.
    case consoleLine(String)

    /// The player closed the window or quit the app.
    case quit
}

/// The events that wait for the host, in the order in which they happened.
///
/// ```swift
/// queue.append(.key(.escape, isDown: true, time: now))
/// while let event = queue.next() { handle(event) }
/// ```
public struct EventQueue: Sendable {
    /// The events that have arrived.
    ///
    /// Those in front of ``firstIndex`` have been taken.
    private var events: [SystemEvent] = []

    /// The position of the event to take next.
    private var firstIndex = 0

    /// Creates an empty queue.
    public init() {}

    /// Adds an event at the end.
    ///
    /// - Parameter event: The event.
    public mutating func append(_ event: SystemEvent) {
        events.append(event)
    }

    /// Takes the oldest event.
    ///
    /// - Returns: The event, or `nil` if none is waiting.
    public mutating func next() -> SystemEvent? {
        guard firstIndex < events.count else {
            events.removeAll(keepingCapacity: true)
            firstIndex = 0
            return nil
        }
        defer { firstIndex += 1 }
        return events[firstIndex]
    }
}
