// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// What a mission pack can add to the game, tried with rules that add a bit of everything.
@Suite("Rules that a mission pack adds")
@ServerActor
struct AddedRulesTests {
    @Test("7.10: a class and all its actions come from the added rules")
    func actions() async throws {
        let room = try await GameRoom(entities: [["classname": "test_bell"]], rules: BellRules())
        #expect(!room.console.contains("doesn't have a spawn function"))
        let bell = try #require(room.entity(ofClass: "test_bell"))
        let other = try room.addVictim()
        try room.change { world, engine in
            try world.touch(bell, by: other, contact: nil, in: &engine)
            try world.use(bell, by: other, activator: other, in: &engine)
            try world.block(bell, by: other, .added(BellRules.block), in: &engine)
            try world.endMove(of: bell, .added(BellRules.end), in: &engine)
            try world.hurt(bell, by: Hit(from: other, at: .zero, damage: 10, cause: .unknown), in: &engine)
            try world.hurt(bell, by: Hit(from: other, at: .zero, damage: 90, cause: .unknown), in: &engine)
        }
        #expect(room.world[bell].keys.message == "spawn touch use block end pain die")
        try await room.run(frames: 2)
        #expect(room.world[bell].keys.message == "spawn touch use block end pain die think")
    }

    @Test("7.10: a class of the base game can be replaced")
    func replacedClass() async throws {
        let room = try await GameRoom(entities: [["classname": "misc_banner"]], rules: BellRules())
        let banner = try #require(room.entity(ofClass: "misc_banner"))
        #expect(room.world[banner].keys.message == "replaced")
        #expect(room.world[banner].think == nil)
    }

    @Test("7.10: an added item is picked up, used and dropped by the added rules")
    func item() async throws {
        let room = try await GameRoom(rules: BellRules())
        let player = try #require(EntityNumber(1))
        let item = Item(
            className: "item_bell", name: "Bell", icon: "i_bell", flags: .powerUp, pickUp: .added(BellRules.pickUp),
            use: .added(BellRules.use), drop: .added(BellRules.drop))
        let (index, bell) = try room.change { world, engine in
            engine[player: player] = SharedPlayer()
            engine[player].isInUse = true
            world[player].health = 100
            world[player].keys.message = ""
            guard let index = world.items.append(item) else { throw EngineError.drop("the list is full") }
            #expect(world.items.index(named: "bell") == index)
            let bell = try world.spawn(in: &engine)
            world[bell].className = "item_bell"
            engine[bell].state.origin = [32, 32, 40]
            try world.callSpawn(bell, in: &engine)
            #expect(world[bell].item == index)
            return (index, bell)
        }
        // It has to drop to the floor first.
        try await room.run(frames: 3)
        try room.change { world, engine in
            try world.touch(bell, by: player, contact: nil, in: &engine)
            #expect(world[player: player]?.belongings[index] == 1)
            #expect(engine[bell].isInUse == false)
            try world.useItem(index, by: player, in: &engine)
            try world.dropItem(index, by: player, in: &engine)
        }
        #expect(room.world[player].keys.message == " pickUp useItem dropItem")
    }
}

/// Rules with a bell, which writes down in its message all that happens to it.
///
/// ```swift
/// let game = BaseGame(rules: BellRules())
/// ```
private struct BellRules: GameRules {
    /// The bell is blocked.
    static let block = AddedAction(1)

    /// The bell's move ends.
    static let end = AddedAction(2)

    /// The bell is picked up.
    static let pickUp = AddedAction(3)

    /// The bell is used.
    static let use = AddedAction(4)

    /// The bell is dropped.
    static let drop = AddedAction(5)

    /// Writes down what happened.
    ///
    /// - Parameters:
    ///   - event: What happened.
    ///   - number: To whom.
    ///   - world: The game's state.
    private func note(_ event: String, _ number: EntityNumber, _ world: inout GameWorld) {
        world[number].keys.message = (world[number].keys.message ?? "") + " " + event
    }

    func spawn(
        _ number: EntityNumber, _ className: String, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        if className == "misc_banner" {
            world[number].keys.message = "replaced"
            return true
        }
        guard className == "test_bell" else { return false }
        world[number].keys.message = "spawn"
        world[number].health = 100
        world[number].vulnerability = .hurt
        world[number].touch = .added(AddedAction(6))
        world[number].use = .added(Self.use)
        world[number].pain = .added(AddedAction(7))
        world[number].death = .added(AddedAction(8))
        return true
    }

    func think(
        _ number: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) { note("think", number, &world) }

    func touch(
        _ number: EntityNumber, by other: EntityNumber, contact: Contact?, _ action: AddedAction,
        world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) { note("touch", number, &world) }

    func use(
        _ number: EntityNumber, by other: EntityNumber?, activator: EntityNumber?, _ action: AddedAction,
        world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) { note("use", number, &world) }

    func block(
        _ number: EntityNumber, by other: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) { note("block", number, &world) }

    func endMove(
        of number: EntityNumber, _ action: AddedAction, world: inout GameWorld, engine: inout some GameEngine
    ) throws(EngineError) { note("end", number, &world) }

    func feelPain(
        _ number: EntityNumber, by hit: Hit, damage: Int32, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) { note("pain", number, &world) }

    func die(
        _ number: EntityNumber, by hit: Hit, damage: Int32, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) {
        note("die", number, &world)
        world[number].think = .added(AddedAction(9))
        world[number].nextThink = world.level.time + 0.1
    }

    func pickUp(
        _ number: EntityNumber, by player: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        note("pickUp", player, &world)
        if let item = world[number].item { world[player: player]?.belongings[item] += 1 }
        return true
    }

    func useItem(
        _ item: ItemIndex, by player: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) { note("useItem", player, &world) }

    func dropItem(
        _ item: ItemIndex, by player: EntityNumber, _ action: AddedAction, world: inout GameWorld,
        engine: inout some GameEngine
    ) throws(EngineError) { note("dropItem", player, &world) }
}
