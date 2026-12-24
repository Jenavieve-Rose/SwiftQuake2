// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// id's bugs in the monsters that the port doesn't have (`Docs/id-bugs.md`).
///
/// The arena, the battles and the hunts (`HuntTests`) compare the same fixes with id's patched C.
@Suite("Bugs of id's monsters")
@ServerActor
struct MonsterBugTests {
    /// Every monster that a map can name, but the drivers of turrets, who need one.
    nonisolated private static let monsters = SpawnClass.allCases.map(\.rawValue).filter {
        $0.hasPrefix("monster_") && $0 != "monster_commander_body" || $0 == "misc_insane"
    }

    /// Starts a room with one monster in its middle, which has begun its duty.
    ///
    /// - Parameters:
    ///   - name: The monster's class.
    ///   - keys: More of its keys.
    /// - Returns: The room and the monster.
    /// - Throws: An error if the level doesn't start, or the monster isn't there.
    private func room(
        with name: String, _ keys: [String: String] = [:]
    ) async throws -> (room: GameRoom, monster: EntityNumber) {
        let own = ["classname": name, "origin": "32 32 32"].merging(keys) { $1 }
        let room = try await GameRoom(entities: [own], hasFloor: true)
        try await room.run(frames: 5)
        return (room, try #require(room.entity(ofClass: name)))
    }

    @Test("B-9.1: a prisoner who holds ground and is made angry does nothing")
    func prisonerWithoutAttack() async throws {
        let (room, prisoner) = try await room(with: "misc_insane", ["spawnflags": "16"])
        let victim = try room.addVictim(health: 1000, at: [50, 32, 32])
        try room.change { world, engine in
            world[prisoner].monster.flags.insert(.standsGround)
            world[prisoner].enemy = engine.reference(to: victim)
            try world.startFight(of: prisoner, in: &engine)
        }
        let isAttacking = try room.change { world, engine in
            world.enemyView.distance = .melee
            return world.decideAttack(of: prisoner, in: &engine)
        }
        #expect(!isAttacking)
        try await room.run(frames: 50)
        #expect(room.server.engine[prisoner].isInUse)
    }

    @Test("B-9.2: a monster whose enemy vanishes in the middle of an attack goes on", arguments: monsters)
    func vanishedEnemy(name: String) async throws {
        let (room, monster) = try await room(with: name)
        for moment in [1, 4, 9, 16] {
            let victim = try room.addVictim(health: 10_000, at: [60, 32, 32])
            try room.change { world, engine in
                guard engine[monster].isInUse else { return }
                world[monster].enemy = engine.reference(to: victim)
                try world.startFight(of: monster, in: &engine)
                guard let kind = world.monster(monster) else { return }
                try attack(monster, as: kind, in: &world, &engine)
            }
            try await room.run(frames: moment)
            try room.change { world, engine in if engine[victim].isInUse { world.free(victim, in: &engine) } }
            try await room.run(frames: 12)
        }
    }

    /// Begins a monster's attack.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - kind: Its behaviour.
    ///   - world: The game's state.
    ///   - engine: The engine.
    /// - Throws: An error if the level ends.
    private func attack<Kind: Monster>(
        _ number: EntityNumber, as kind: Kind.Type, in world: inout GameWorld, _ engine: inout ServerEngine
    ) throws {
        if kind.abilities.contains(.shoots) { try kind.attack(number, world: &world, engine: &engine) }
    }

    @Test("B-9.3: a flyer that its own step kills is gone, and nothing is left of it", arguments: [true, false])
    func removedByStep(isWalking: Bool) async throws {
        let (room, flyer) = try await room(with: "monster_flyer")
        try room.change { world, engine in
            let trap = try world.spawn(in: &engine)
            world[trap].touch = .hurt
            world[trap].damage = 1000
            engine[trap].solidity = .trigger
            engine[trap].box = BoundingBox(from: [-32, -32, -32], to: [32, 32, 32])
            engine[trap].state.origin = [32, 32, 32]
            engine.link(trap)
            let goal = try world.spawn(in: &engine)
            engine[goal].state.origin = [60, 32, 32]
            world[flyer].goal = engine.reference(to: goal)
            world[flyer].enemy = engine.reference(to: goal)
            if isWalking {
                try Flyer.walk(flyer, world: &world, engine: &engine)
                try world.thinkAsMonster(flyer, in: &engine)
            } else {
                try world.step(flyer, MonsterStep<Flyer.Act>.Gait.move, by: 4, in: &engine)
            }
        }
        #expect(!room.server.engine[flyer].isInUse)
        #expect(room.world[flyer].nextThink == 0)
        #expect(room.world[flyer].goal == nil)
        #expect(room.world[flyer].monster.linkCount == 0)
    }

    @Test("B-9.4: a driver without a turret is left out, with a message")
    func driverWithoutTurret() async throws {
        let room = try await GameRoom(entities: [["classname": "turret_driver", "target": "nowhere"]])
        try await room.run(frames: 5)
        #expect(room.entity(ofClass: "turret_driver") == nil)
        #expect(room.console.contains("has no turret"))
        #expect(room.world.level.monsterCount == 0)
    }

    @Test("B-9.5: the sparks of a technician hurt only within reach", arguments: [(20, true), (90, false)])
    func sparks(distance: Int, hurts: Bool) async throws {
        let (room, technician) = try await room(with: "monster_floater")
        let victim = try room.addVictim(health: 1000, at: [32, 32, 32])
        try room.change { world, engine in
            engine[technician].state.origin.x = 32 - Float(distance) - 32
            engine.link(technician)
            world[technician].enemy = engine.reference(to: victim)
            try Technician.perform(.zap, by: technician, world: &world, engine: &engine)
        }
        #expect((room.world[victim].health < 1000) == hurts)
    }

    @Test("B-9.8: a soldier knows its full health, and shows its wounds")
    func woundedSoldier() async throws {
        let (room, soldier) = try await room(with: "monster_soldier")
        #expect(room.world[soldier].maximumHealth == room.world[soldier].health)
        let skin = room.server.engine[soldier].state.skin
        try room.change { world, engine in
            world[soldier].health = 5
            world.showWounds(of: soldier, in: &engine)
        }
        #expect(room.server.engine[soldier].state.skin != skin)
    }

    @Test("B-9.12: dead infantry and mutants lie still", arguments: ["monster_infantry", "monster_mutant"])
    func quietCorpse(name: String) async throws {
        let (room, monster) = try await room(with: name)
        try room.change { world, _ in world[monster].health = 1 }
        try room.change { world, engine in
            try world.hurt(monster, by: Hit(from: .world, at: .zero, damage: 5, cause: .unknown), in: &engine)
        }
        try await room.run(frames: 60)
        #expect(room.world[monster].life == .dead)
        #expect(room.world[monster].nextThink == 0 || room.world[monster].think == .fliesArrive)
    }

    @Test("B-9.14: a medic that breaks off frees the body and takes the glow away")
    func brokenHealing() async throws {
        let (room, medic) = try await room(with: "monster_medic")
        let body = try room.addVictim(health: 0)
        try room.change { world, engine in
            world[medic].monster.flags.insert(.isMedic)
            world[medic].enemy = engine.reference(to: body)
            engine[body].owner = engine.reference(to: medic)
            world[body].monster.flags.insert(.isBeingRevived)
            world.leavePatient(of: medic, in: &engine)
        }
        #expect(!room.world[medic].monster.flags.contains(.isMedic))
        #expect(room.server.engine[body].owner == nil)
        #expect(!room.world[body].monster.flags.contains(.isBeingRevived))
    }

    @Test("B-9.17: the keys of the last entity in a map are gone once the level has begun")
    func leftoverKeys() async throws {
        let room = try await GameRoom(entities: [["classname": "monster_berserk", "item": "key_blue_key"]])
        #expect(room.world.spawnKeys.item == nil)
    }

    @Test("B-9.22: a monster that follows a sound doesn't see with another monster's eyes")
    func ownEyes() async throws {
        let (room, monster) = try await room(with: "monster_berserk")
        let noise = try room.addVictim(at: [60, 32, 32])
        let isAttacking = try room.change { world, engine in
            world[noise].teleportTime = world.level.time
            world[monster].enemy = engine.reference(to: noise)
            world[monster].goal = engine.reference(to: noise)
            world[monster].monster.flags.insert(.followsSound)
            world.enemyView.isVisible = true
            return try world.dealWithEnemy(of: monster, in: &engine)
        }
        #expect(!isAttacking)
        #expect(!room.world.enemyView.isVisible)
    }

    @Test("B-9.23: the sounds of a dying driver are there on a map without infantry")
    func soundOfDriver() async throws {
        let room = try await GameRoom()
        try room.change { world, engine in
            let driver = try world.spawn(in: &engine)
            world[driver].health = -1
            world[driver].gibHealth = -40
            let hit = Hit(from: .world, at: .zero, damage: 1, cause: .unknown)
            try TurretDriver.die(driver, by: hit, damage: 1, world: &world, engine: &engine)
        }
        let texts = room.server.engine.configStrings
        #expect(
            (0..<2080).compactMap { ConfigStringIndex(rawValue: $0) }.contains {
                texts[$0].hasPrefix("infantry/infdeth")
            })
    }

    @Test("B-9.26: a monster that someone without a name kills just dies")
    func namelessKiller() async throws {
        let (room, monster) = try await room(with: "monster_berserk")
        let nobody = try #require(EntityNumber(1))
        #expect(room.world[nobody].className == nil || !room.server.engine[nobody].isInUse)
        try room.kill(monster, by: nobody)
        #expect(room.world.level.killedMonsterCount == 1)
    }

    @Test("B-9.27: Jorg's guns are heard as long as he fires", arguments: [(true, true), (false, false)])
    func spinningGuns(isTooSoon: Bool, isHeard: Bool) async throws {
        let (room, jorg) = try await room(with: "monster_jorg")
        let sound = SoundIndex(rawValue: 9)
        try room.change { world, engine in
            engine[jorg].state.sound = sound
            world[jorg].nextPain = isTooSoon ? world.level.time + 1 : 0
            let hit = Hit(from: .world, at: .zero, damage: 90, cause: .unknown)
            try Jorg.feelPain(jorg, by: hit, damage: 90, world: &world, engine: &engine)
        }
        #expect((room.server.engine[jorg].state.sound == sound) == isHeard)
    }
}
