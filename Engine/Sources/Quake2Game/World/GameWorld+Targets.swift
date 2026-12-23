// SPDX-License-Identifier: GPL-2.0-or-later
// G_UseTargets, G_TouchTriggers and KillBox of id's game/g_utils.c.
import Quake2Collision
import Quake2Foundation
public import Quake2Networking

extension GameWorld {
    /// The most entities that are touched at once (`MAX_EDICTS`).
    private static let touchLimit = 1024

    // MARK: Targets

    /// Sets off everything that an entity's target names, and removes what its kill target names (`G_UseTargets`).
    ///
    /// With a delay, a small entity is left behind that does it later.
    ///
    /// - Parameters:
    ///   - number: The entity whose targets go off.
    ///   - activator: Whoever began it, who gets the entity's text; or `nil`.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func useTargets(
        of number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        if self[number].delay != 0 {
            try useTargetsLater(of: number, activator: activator, in: &engine)
            return
        }
        showMessage(of: number, to: activator, in: &engine)
        let use = engine.reference(to: number)
        if let name = self[number].keys.killTarget {
            var victim: EntityNumber?
            while let found = entity(named: name, after: victim, in: engine) {
                victim = found
                free(found, in: &engine)
                guard isPresent(use, in: engine) else {
                    engine.log("entity was removed while using killtargets\n")
                    return
                }
            }
        }
        guard let name = self[number].keys.target else { return }
        var target: EntityNumber?
        while let found = entity(named: name, after: target, in: engine) {
            target = found
            // A door opens and closes its area portals itself, so they don't go off with its other targets.
            if isClass(found, "func_areaportal"),
                isClass(number, "func_door") || isClass(number, "func_door_rotating")
            {
                continue
            }
            if found == number {
                engine.log("WARNING: Entity used itself.\n")
            } else {
                try self.use(found, by: number, activator: activator, in: &engine)
            }
            guard isPresent(use, in: engine) else {
                engine.log("entity was removed while using targets\n")
                return
            }
        }
    }

    /// Leaves a small entity behind that sets off the targets later.
    ///
    /// - Parameters:
    ///   - number: The entity whose targets go off.
    ///   - activator: Whoever began it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the game is full.
    private mutating func useTargetsLater(
        of number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        let later = try spawn(in: &engine)
        self[later].className = "DelayedUse"
        self[later].nextThink = level.time + self[number].delay
        self[later].think = .fireDelayedTargets
        self[later].activator = activator.map { engine.reference(to: $0) }
        if activator == nil { engine.log("Think_Delay with no activator\n") }
        self[later].keys.message = self[number].keys.message
        self[later].keys.target = self[number].keys.target
        self[later].keys.killTarget = self[number].keys.killTarget
    }

    /// Shows an entity's text to whoever set it off, with a sound.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - activator: Whoever set it off. id's code read through a null pointer if there was no one.
    ///   - engine: What the game can ask of the server.
    private func showMessage(
        of number: EntityNumber, to activator: EntityNumber?, in engine: inout some GameEngine
    ) {
        guard let message = self[number].keys.message, let activator,
            !engine[activator].flags.contains(.monster)
        else { return }
        engine.showInCenter(message, to: activator)
        let noise = self[number].noise
        if noise != .none {
            engine.play(SoundRequest(noise, of: activator))
        } else {
            engine.play("misc/talk1.wav", of: activator)
        }
    }

    /// Returns whether the entity that a reference was made for is still there.
    ///
    /// - Parameters:
    ///   - reference: The reference.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if the entity has left the game, even if another has its place.
    func isPresent(_ reference: EntityReference, in engine: borrowing some GameEngine) -> Bool {
        guard let number = engine.entity(reference) else { return false }
        return engine[number].isInUse
    }

    /// Returns whether an entity is of a kind, whether its name has capital or small letters.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - className: The name of the kind.
    /// - Returns: `true` if it is.
    func isClass(_ number: EntityNumber, _ className: String) -> Bool {
        self[number].className?.isEqualIgnoringASCIICase(to: className) == true
    }

    // MARK: Touching

    /// Lets an entity touch the triggers in which it is (`G_TouchTriggers`).
    ///
    /// The dead don't set off triggers.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func touchTriggers(
        with number: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        if isPlayer(number) || engine[number].flags.contains(.monster), self[number].health <= 0 { return }
        let triggers = engine.entities(in: engine[number].absoluteBox, of: .trigger, limit: Self.touchLimit)
        // A trigger can be removed by one before it.
        for trigger in triggers where engine[trigger].isInUse {
            try touch(trigger, by: number, contact: nil, in: &engine)
        }
    }

    /// Kills everything in the place that an entity is about to take (`KillBox`).
    ///
    /// id's function also says whether the place is free. It always says no, because a trace that hits nothing gives
    /// the map as what it hit, and no caller asks.
    ///
    /// - Parameters:
    ///   - number: The entity, which isn't linked yet.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    public mutating func clearSpace(for number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        while true {
            let origin = engine[number].state.origin
            let query = TraceQuery(from: origin, to: origin, box: engine[number].box, mask: .playerSolidMask)
            guard let hit = engine.trace(query, passing: nil).entity else { return }
            let blow = Hit(from: number, at: origin, damage: 100_000, options: .ignoresProtection, cause: .telefrag)
            try hurt(hit, by: blow, in: &engine)
            if engine[hit].solidity != .none { return }
        }
    }
}
