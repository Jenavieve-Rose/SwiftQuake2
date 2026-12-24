// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// Every spawn class and every action does something, also for an entity that has nothing it needs (bug B-7.4).
///
/// The game stops a debug build at an action or a class without a handler.
@Suite("Handlers of classes and actions")
@ServerActor
struct HandlerTests {
    /// The actions of `use`.
    static let uses: [UseAction] = [
        .platform, .rotating, .button, .door, .train, .elevator, .timer, .conveyor, .secretDoor, .killBox, .trigger,
        .triggerEnable, .relay, .key, .counter, .hurt, .temporaryEntity, .speaker, .help, .secret, .goal, .explosion,
        .changeLevel, .splash, .spawner, .blaster, .crossLevelTrigger, .laser, .lightRamp, .earthquake, .item,
        .areaPortal, .light, .wall, .object, .explosive, .explosiveSpawn, .blackHole, .commanderBody, .ship, .bomb,
        .satelliteDish, .display, .clock, .monster, .monsterAppear, .actor, .bossStand,
        .added(AddedAction(1)),
    ]

    /// The actions of `think`.
    static let thoughts: [ThinkAction] = [
        .free, .fireDelayedTargets, .settleOnFloor, .moveBegin, .moveFinal, .moveDone, .moveAccelerating, .turnBegin,
        .turnFinal, .turnDone, .platformGoDown, .buttonReturn, .doorGoDown, .doorMatchSpeeds, .doorSpawnTrigger,
        .trainFind, .trainNext, .elevatorFind, .timerFire, .secretDoorSlide, .secretDoorReturn, .secretDoorClose,
        .triggerReady, .explosionExplode, .crossLevelCheck, .laserStart, .laserFire, .lightRamp, .earthquake,
        .itemDropToFloor, .itemRespawn, .itemMakeTouchable, .megaHealth, .gibSettle, .viewThing, .objectRelease,
        .barrelExplode, .animate(.blackHole), .animate(.easterTank), .animate(.easterChick),
        .animate(.secondEasterChick), .animate(.banner), .commanderBodyFall, .commanderBodyDrop, .satelliteDishTurn,
        .clockCount, .bombTilt, .turretStart, .turretAim, .nameStart, .addStarts, .grenadeExplode, .bfgBurn,
        .bfgFlash, .monster, .monsterStart(.walks), .monsterStart(.flies), .monsterStart(.swims), .monsterAppear,
        .fliesArrive, .fliesLeave, .driverStart, .driver, .bossExplode, .icarusFall, .makronTorso, .makronAppear,
        .bossStand, .added(AddedAction(1)),
    ]

    /// The actions of `touch`.
    static let touches: [TouchAction] = [
        .platformTrigger, .rotatingHurt, .button, .doorTrigger, .doorMessage, .trigger, .push, .hurt, .gravity,
        .monsterJump, .item, .droppedItem, .gib, .pathCorner, .combatPoint, .objectCrush, .barrelPush, .bombExplode,
        .teleporter, .blasterBolt, .actorCorner, .grenade, .rocket, .bfg,
        .mutantJump, .added(AddedAction(1)),
    ]

    /// The actions of `endfunc`.
    static let endings: [MoveEnding] = [
        .platformAtTop, .platformAtBottom, .buttonPressed, .buttonReleased, .doorAtTop, .doorAtBottom, .trainAtCorner,
        .secretDoorAside, .secretDoorOpen, .secretDoorHalfway, .secretDoorClosed, .added(AddedAction(1)),
    ]

    @Test("T7.6: every class of id's game appears", arguments: [0, 1])
    func classes(deathmatch: Int) async throws {
        let room = try await GameRoom(settings: ["deathmatch": "\(deathmatch)"])
        for kind in SpawnClass.allCases where kind != .worldspawn {
            let hasChanged = try room.change { world, engine in
                let number = try world.spawn(in: &engine)
                world[number].className = kind.rawValue
                world[number].keys.model = "*1"
                world.spawnKeys.item = "key_blue_key"
                world.spawnKeys.noise = "world/drip"
                let before = "\(world[number]) \(engine[number])"
                try world.callSpawn(number, in: &engine)
                return before != "\(world[number]) \(engine[number])"
            }
            // Others look for these places, which do nothing themselves.
            let passive: [SpawnClass] = [.infoPlayerStart, .infoPlayerIntermission, .infoNotnull]
            #expect(hasChanged || passive.contains(kind), "\(kind)")
        }
        #expect(!room.console.contains("doesn't have a spawn function"))
    }

    @Test("T7.6, B-7.4: every action copes with an entity that has nothing, and with nobody who sets it off")
    func bareEntities() async throws {
        let room = try await GameRoom()
        for action in Self.uses {
            try room.withBareEntity { world, engine, number in
                world[number].use = action
                world[number].keys.message = "text"
                world[number].count = 2
                try world.use(number, by: nil, activator: nil, in: &engine)
            }
        }
        for action in Self.thoughts {
            try room.withBareEntity { world, engine, number in try world.think(number, action, in: &engine) }
        }
        for action in Self.endings {
            try room.withBareEntity { world, engine, number in try world.endMove(of: number, action, in: &engine) }
        }
    }

    @Test("T7.6, B-7.4: every action copes with something that is gone after the first hit")
    func fragileVictims() async throws {
        let room = try await GameRoom()
        for action in Self.touches {
            let victim = try room.addVictim(health: 1)
            try room.withBareEntity { world, engine, number in
                world[number].touch = action
                world[number].damage = 50
                world[victim].death = .free
                try world.touch(number, by: victim, contact: nil, in: &engine)
            }
        }
        for action: BlockedAction in [
            .platform, .rotating, .door, .train, .secretDoor, .turret, .added(AddedAction(1)),
        ] {
            let victim = try room.addVictim(health: 1)
            try room.withBareEntity { world, engine, number in
                world[victim].death = .free
                world[number].damage = 50
                try world.block(number, by: victim, action, in: &engine)
            }
        }
        let deaths: [DeathAction] = [
            .free, .button, .door, .secretDoor, .explosive, .barrel, .deadSoldier, .body, .player, .monster,
            .added(AddedAction(1)),
        ]
        for action in deaths {
            let victim = try room.addVictim(health: 1)
            try room.change { world, engine in
                world[victim].death = action
                try world.hurt(victim, by: Hit(from: victim, at: .zero, damage: 10, cause: .unknown), in: &engine)
            }
        }
    }
}

extension GameRoom {
    /// Makes an entity without anything, does something with it, and removes all that is left of it.
    ///
    /// - Parameter body: What is done.
    /// - Throws: What the body throws.
    fileprivate func withBareEntity(
        _ body: (inout GameWorld, inout ServerEngine, EntityNumber) throws -> Void
    ) throws {
        try change { world, engine in
            let number = try world.spawn(in: &engine)
            world[number].className = "bare"
            try body(&world, &engine, number)
            if engine[number].isInUse { world.free(number, in: &engine) }
        }
    }
}
