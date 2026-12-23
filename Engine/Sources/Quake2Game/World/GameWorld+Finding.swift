// SPDX-License-Identifier: GPL-2.0-or-later
// G_Find, findradius and G_PickTarget of id's game/g_utils.c.
import Quake2Foundation
public import Quake2Networking

extension GameWorld {
    /// How many entities of one name can be chosen from (`MAXCHOICES`).
    private static let choiceLimit = 8

    /// Returns the next entity after another that has a name (`G_Find` for `targetname`).
    ///
    /// Capital and small letters are the same.
    ///
    /// - Parameters:
    ///   - name: The name.
    ///   - previous: The entity after which to look, or `nil` to begin with the world.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The entity, or `nil` if there are no more.
    public func entity(
        named name: String, after previous: EntityNumber? = nil, in engine: borrowing some GameEngine
    ) -> EntityNumber? {
        next(after: previous, in: engine) { $0.keys.name?.isEqualIgnoringASCIICase(to: name) == true }
    }

    /// Returns the next entity after another that is of a kind (`G_Find` for `classname`).
    ///
    /// - Parameters:
    ///   - className: The name of the kind.
    ///   - previous: The entity after which to look, or `nil` to begin with the world.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The entity, or `nil` if there are no more.
    public func entity(
        ofClass className: String, after previous: EntityNumber? = nil, in engine: borrowing some GameEngine
    ) -> EntityNumber? {
        next(after: previous, in: engine) { $0.className?.isEqualIgnoringASCIICase(to: className) == true }
    }

    /// Returns the next entity whose middle is near a point (`findradius`).
    ///
    /// Entities through which everything passes aren't found.
    ///
    /// - Parameters:
    ///   - point: The point.
    ///   - radius: How far away the middle of an entity's box may be.
    ///   - previous: The entity after which to look, or `nil` to begin with the world.
    ///   - engine: What the game can ask of the server.
    /// - Returns: The entity, or `nil` if there are no more.
    public func entity(
        near point: SIMD3<Float>, within radius: Float, after previous: EntityNumber?,
        in engine: borrowing some GameEngine
    ) -> EntityNumber? {
        for index in ((previous?.index ?? -1) + 1)..<max(engine.entityCount, (previous?.index ?? -1) + 1) {
            guard let number = EntityNumber(index) else { break }
            let shared = engine[number]
            guard shared.isInUse, shared.solidity != .none else { continue }
            // id adds and subtracts in double precision here, because of the constant 0.5.
            let middle = SIMD3<Double>(shared.box.minimum + shared.box.maximum) * 0.5
            let away = SIMD3<Float>(SIMD3<Double>(point) - (SIMD3<Double>(shared.state.origin) + middle))
            if away.length <= radius { return number }
        }
        return nil
    }

    /// Chooses one of the entities that have a name, by chance (`G_PickTarget`).
    ///
    /// - Parameters:
    ///   - name: The name, or `nil`, which finds nothing and is noted on the console.
    ///   - engine: What the game can ask of the server.
    /// - Returns: One of the first eight, or `nil` if there is none. Only a choice takes a random number.
    public mutating func pickTarget(named name: String?, in engine: inout some GameEngine) -> EntityNumber? {
        guard let name else {
            engine.log("G_PickTarget called with NULL targetname\n")
            return nil
        }
        var choices: [EntityNumber] = []
        while choices.count < Self.choiceLimit, let found = entity(named: name, after: choices.last, in: engine) {
            choices.append(found)
        }
        guard !choices.isEmpty else {
            engine.log("G_PickTarget: target \(name) not found\n")
            return nil
        }
        return choices[Int(random.next()) % choices.count]
    }

    /// Returns the next entity in use that a test accepts.
    ///
    /// - Parameters:
    ///   - previous: The entity after which to look, or `nil` to begin with the world.
    ///   - engine: What the game can ask of the server.
    ///   - accepts: The test of an entity's private part.
    /// - Returns: The entity, or `nil` if there are no more.
    private func next(
        after previous: EntityNumber?, in engine: borrowing some GameEngine, where accepts: (GameEntity) -> Bool
    ) -> EntityNumber? {
        var index = (previous?.index ?? -1) + 1
        while index < engine.entityCount, let number = EntityNumber(index) {
            if engine[number].isInUse, accepts(self[number]) { return number }
            index += 1
        }
        return nil
    }
}
