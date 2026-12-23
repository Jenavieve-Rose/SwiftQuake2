// SPDX-License-Identifier: GPL-2.0-or-later
// SV_EmitPacketEntities of id's server/sv_ents.c, and CL_ParsePacketEntities of client/cl_ents.c.
import Quake2Foundation

/// What each entity is like when it comes into view (`sv.baselines`).
///
/// The server sends them before the first frame, so that a new entity costs little.
///
/// ```swift
/// var baselines = EntityBaselines()
/// baselines[delta.number] = delta.applied(to: EntityState(number: delta.number))
/// ```
public struct EntityBaselines: Sendable, Hashable {
    /// The states that have been set.
    private var states: [EntityNumber: EntityState] = [:]

    /// Creates a list in which every entity is nothing at the origin.
    public init() {}

    /// The state of an entity when it comes into view.
    ///
    /// - Parameter number: The entity.
    public subscript(number: EntityNumber) -> EntityState {
        get {
            // An entity without a baseline is described from zeros, its number among them.
            states[number] ?? EntityState(number: .world)
        }
        set { states[number] = newValue }
    }
}

extension EntityChange {
    /// Finds what to tell a client about the entities that it sees (`SV_EmitPacketEntities`).
    ///
    /// - Parameters:
    ///   - old: The entities of the frame that the client has, by number. Empty if it has none.
    ///   - new: The entities of the new frame, by number.
    ///   - baselines: What entities are like when they come into view.
    ///   - playerLimit: How many can play. The entities up to that number are players, whose old place is always sent.
    /// - Returns: The changes in the order of the entities' numbers.
    /// - Complexity: O(*n*), where *n* is the number of entities in both frames.
    public static func changes(
        from old: [EntityState], to new: [EntityState], baselines: EntityBaselines, playerLimit: Int
    ) -> [EntityChange] {
        var changes: [EntityChange] = []
        var oldIndex = 0
        for state in new {
            while oldIndex < old.count, old[oldIndex].number < state.number {
                changes.append(.removed(old[oldIndex].number))
                oldIndex += 1
            }
            let delta: EntityDelta?
            if oldIndex < old.count, old[oldIndex].number == state.number {
                delta = EntityDelta(from: old[oldIndex], to: state, isNew: state.number.index <= playerLimit)
                oldIndex += 1
            } else {
                delta = EntityDelta(from: baselines[state.number], to: state, isNew: true, isForced: true)
            }
            if let delta { changes.append(.changed(delta)) }
        }
        return changes + old[oldIndex...].map { .removed($0.number) }
    }

    /// Returns the entities of a new frame (`CL_ParsePacketEntities`).
    ///
    /// - Parameters:
    ///   - changes: What the server said about them, in the order of their numbers.
    ///   - old: The entities of the frame that the new one is described from, by number.
    ///   - baselines: What entities are like when they come into view.
    /// - Returns: The entities by number.
    /// - Throws: `MalformedDataError` if something is gone that wasn't there.
    /// - Complexity: O(*n*), where *n* is the number of entities in both frames.
    public static func apply(
        _ changes: [EntityChange], to old: [EntityState], baselines: EntityBaselines
    ) throws(MalformedDataError) -> [EntityState] {
        var new: [EntityState] = []
        var oldIndex = 0
        for change in changes {
            while oldIndex < old.count, old[oldIndex].number < change.number {
                new.append(old[oldIndex].unchanged)
                oldIndex += 1
            }
            let isKnown = oldIndex < old.count && old[oldIndex].number == change.number
            switch change {
            case .changed(let delta):
                new.append(delta.applied(to: isKnown ? old[oldIndex] : baselines[change.number]))
            case .removed(let number):
                guard isKnown else {
                    throw MalformedDataError(
                        file: "server message", section: "entities", offset: 0,
                        reason: .invalid("entity \(number.index) is gone, but wasn't there"))
                }
            }
            if isKnown { oldIndex += 1 }
        }
        return new + old[oldIndex...].map(\.unchanged)
    }
}

extension EntityState {
    /// The entity in the next frame if nothing is said about it: at rest, and without an event.
    fileprivate var unchanged: EntityState {
        var state = self
        state.oldOrigin = origin
        state.event = .none
        return state
    }
}
