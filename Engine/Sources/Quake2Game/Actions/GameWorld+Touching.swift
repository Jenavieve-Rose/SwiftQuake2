// SPDX-License-Identifier: GPL-2.0-or-later
// Calls the functions that id's game stores in the fields touch, blocked, pain and die.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Lets something touch an entity, if the entity notices that.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - other: What touches it.
    ///   - contact: Where it touches it, or `nil`.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func touch(
        _ number: EntityNumber, by other: EntityNumber, contact: Contact?, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch self[number].touch {
        case nil: break
        case .platformTrigger: try touchPlatform(number, by: other, in: &engine)
        case .rotatingHurt:
            guard self[number].angularVelocity != .zero else { return }
            try crush(other, with: number, damage: self[number].damage, in: &engine)
        case .button:
            guard isPlayer(other), self[other].health > 0 else { return }
            try pressButton(number, by: other, in: &engine)
        case .doorTrigger: try touchDoorTrigger(number, by: other, in: &engine)
        case .doorMessage: touchDoor(number, by: other, in: &engine)
        case .trigger: try touchTrigger(number, by: other, in: &engine)
        case .push: touchPushField(number, by: other, in: &engine)
        case .hurt: try touchHurtField(number, by: other, in: &engine)
        case .gravity: self[other].gravity = self[number].gravity
        case .monsterJump: touchJumpField(number, by: other, in: engine)
        case .item: try touchItem(number, by: other, in: &engine)
        case .droppedItem:
            guard other != engine.entity(engine[number].owner) else { return }
            try touchItem(number, by: other, in: &engine)
        case .gib: touchGib(number, contact: contact, in: &engine)
        case .pathCorner: try touchPathCorner(number, by: other, in: &engine)
        case .combatPoint: try touchCombatPoint(number, by: other, in: &engine)
        case .actorCorner: try touchActorCorner(number, by: other, in: &engine)
        case .mutantJump: try Mutant.land(number, on: other, world: &self, engine: &engine)
        case .objectCrush: try touchObject(number, by: other, contact: contact, in: &engine)
        case .barrelPush: try pushBarrel(number, by: other, in: &engine)
        case .bombExplode: try explodeBomb(number, in: &engine)
        case .teleporter: try teleport(other, from: number, in: &engine)
        case .blasterBolt: try touchBolt(number, by: other, contact: contact, in: &engine)
        case .grenade: try touchGrenade(number, by: other, contact: contact, in: &engine)
        case .rocket: try touchRocket(number, by: other, contact: contact, in: &engine)
        case .bfg: try touchBFG(number, by: other, contact: contact, in: &engine)
        case .added(let action):
            let rules = rules
            try rules.touch(number, by: other, contact: contact, action, world: &self, engine: &engine)
        }
    }

    /// Tells a mover that something is in its way.
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - other: What is in its way.
    ///   - action: What the mover does.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func block(
        _ number: EntityNumber, by other: EntityNumber, _ action: BlockedAction, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch action {
        case .platform: try blockPlatform(number, by: other, in: &engine)
        case .rotating: try crush(other, with: number, damage: self[number].damage, in: &engine)
        case .door: try blockDoor(number, by: other, in: &engine)
        case .train: try blockTrain(number, by: other, in: &engine)
        case .secretDoor: try blockSecretDoor(number, by: other, in: &engine)
        case .turret: try blockTurret(number, by: other, in: &engine)
        case .added(let action):
            let rules = rules
            try rules.block(number, by: other, action, world: &self, engine: &engine)
        }
    }

    /// Tells an entity that it was hurt.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - hit: The hit.
    ///   - damage: How much health it cost.
    ///   - action: What the entity does.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, _ action: PainAction, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch action {
        case .monster: try monster(number)?.feelPain(number, by: hit, damage: damage, world: &self, engine: &engine)
        case .player: break  // It is shown at the end of the frame, by showHarm.
        case .added(let action):
            let rules = rules
            try rules.feelPain(number, by: hit, damage: damage, action, world: &self, engine: &engine)
        }
    }

    /// Lets an entity die.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - hit: The hit that killed it.
    ///   - damage: How much health it cost.
    ///   - action: What the entity does.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, _ action: DeathAction, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch action {
        case .free: free(number, in: &engine)
        case .button: try shootButton(number, by: hit.attacker, in: &engine)
        case .door: try shootDoor(number, by: hit.attacker, in: &engine)
        case .secretDoor:
            self[number].vulnerability = .none
            try openSecretDoor(number, in: &engine)
        case .explosive: try breakExplosive(number, by: hit.inflictor, attacker: hit.attacker, in: &engine)
        case .barrel: lightBarrel(number, by: hit.attacker, in: &engine)
        case .monster: try monster(number)?.die(number, by: hit, damage: damage, world: &self, engine: &engine)
        case .player: try killPlayer(number, by: hit, damage: damage, in: &engine)
        case .body: try hitBody(number, damage: damage, in: &engine)
        case .deadSoldier: try tearDeadSoldier(number, damage: damage, in: &engine)
        case .added(let action):
            let rules = rules
            try rules.die(number, by: hit, damage: damage, action, world: &self, engine: &engine)
        }
    }
}
