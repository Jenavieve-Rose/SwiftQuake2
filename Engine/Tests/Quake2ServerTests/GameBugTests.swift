// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Collision
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@testable import Quake2Game
@testable import Quake2Server

/// id's bugs in the game that the port doesn't have (`Docs/id-bugs.md`).
@Suite("Bugs of id's game")
@ServerActor
struct GameBugTests {
    @Test("B-7.1: a reference to a removed entity doesn't lead to the one that takes its place")
    func staleReferences() async throws {
        let room = try await GameRoom()
        let first = try room.addVictim()
        let reference = room.server.engine.reference(to: first)
        try room.change { world, engine in world.free(first, in: &engine) }
        #expect(room.server.engine.entity(reference) == nil)
        // A place is used again after half a second.
        try await room.run(frames: 30)
        #expect(try room.addVictim() == first)
        #expect(room.server.engine.entity(reference) == nil)
    }

    @Test("B-7.2: target_spawner leaves something alone that removed itself")
    func spawnedAndRemoved() async throws {
        let spawner = ["classname": "target_spawner", "target": "info_null", "speed": "100"]
        let room = try await GameRoom(entities: [spawner])
        let number = try #require(room.entity(ofClass: "target_spawner"))
        let count = room.server.engine.entityCount
        try room.change { world, engine in try world.use(number, by: nil, activator: nil, in: &engine) }
        let place = try #require(EntityNumber(count))
        #expect(!room.server.engine[place].isInUse)
        #expect(room.world[place].velocity == .zero)
    }

    @Test("B-7.3: a player keeps the turn of the view when a turning mover is blocked")
    func blockedTurn() async throws {
        let room = try await GameRoom()
        let player = try #require(EntityNumber(1))
        let blocker = try room.addVictim(at: [32, 32, 9])
        // The mover would press the blocker into the slab.
        try room.addSlab(at: [32, 32, -21])
        try room.change { world, engine in
            engine[player: player] = SharedPlayer()
            engine[player: player]?.state.movement.angleOffsets.y = 77
            engine[player].isInUse = true
            engine[player].solidity = .box
            engine[player].clipMask = .playerSolidMask
            engine[player].box = BoundingBox(from: [-4, -4, -4], to: [4, 4, 4])
            engine[player].state.origin = [10, 32, 40]
            world[player].movement = .walk
            engine.link(player)
            world[blocker].movement = .fly
            engine[blocker].clipMask = .playerSolidMask
            let mover = try world.spawn(in: &engine)
            world[mover].movement = .push
            engine[mover].solidity = .box
            engine[mover].box = BoundingBox(from: [-30, -30, -1], to: [30, 30, 1])
            engine[mover].state.origin = [32, 32, 34]
            engine.link(mover)
            world[player].ground = engine.reference(to: mover)
            world[player].groundLinkCount = engine[mover].linkCount
            world[mover].angularVelocity = [0, 100, 0]
            world[mover].velocity = [0, 0, -300]
        }
        try await room.run()
        #expect(room.server.engine[player: player]?.state.movement.angleOffsets.y == 77)
    }

    @Test("B-7.11: a player turns with what turns under the feet")
    func ride() async throws {
        let room = try await GameRoom()
        let player = try #require(EntityNumber(1))
        try room.change { world, engine in
            engine[player: player] = SharedPlayer()
            engine[player].isInUse = true
            engine[player].solidity = .box
            engine[player].box = BoundingBox(from: [-4, -4, -4], to: [4, 4, 4])
            engine[player].state.origin = [32, 32, 40]
            world[player].movement = .walk
            engine.link(player)
            let disc = try world.spawn(in: &engine)
            world[disc].movement = .push
            engine[disc].solidity = .box
            engine[disc].box = BoundingBox(from: [-30, -30, -1], to: [30, 30, 1])
            engine[disc].state.origin = [32, 32, 34]
            engine.link(disc)
            world[player].ground = engine.reference(to: disc)
            world[player].groundLinkCount = engine[disc].linkCount
            world[disc].angularVelocity = [0, 900, 0]
        }
        try await room.run()
        // A quarter of a circle in a tenth of a second.
        #expect(room.server.engine[player: player]?.state.movement.angleOffsets.y == 16384)
    }

    @Test("B-7.11: a player who stays behind what turns keeps the turn of the view")
    func stayBehind() async throws {
        let room = try await GameRoom()
        let player = try #require(EntityNumber(1))
        try room.addSlab(at: [32, 32, 70])
        try room.change { world, engine in
            engine[player: player] = SharedPlayer()
            engine[player: player]?.state.movement.angleOffsets.y = 77
            engine[player].isInUse = true
            engine[player].solidity = .box
            engine[player].clipMask = .playerSolidMask
            engine[player].box = BoundingBox(from: [-4, -4, -4], to: [4, 4, 4])
            engine[player].state.origin = [32, 32, 50]
            world[player].movement = .walk
            engine.link(player)
            let lift = try world.spawn(in: &engine)
            world[lift].movement = .push
            engine[lift].solidity = .box
            engine[lift].box = BoundingBox(from: [-2, -2, -1], to: [2, 2, 1])
            engine[lift].state.origin = [32, 10, 34]
            engine.link(lift)
            world[player].ground = engine.reference(to: lift)
            world[player].groundLinkCount = engine[lift].linkCount
            world[lift].angularVelocity = [0, 100, 0]
            // Up to where the slab is, so that the player can't follow.
            world[lift].velocity = [0, 0, 200]
        }
        try await room.run()
        #expect(room.server.engine[player].state.origin.z == 50)
        #expect(room.server.engine[player: player]?.state.movement.angleOffsets.y == 77)
    }

    @Test("B-7.4: a laser between two that it can't hurt goes on")
    func laserLoop() async throws {
        let room = try await GameRoom()
        for _ in 0..<2 {
            let victim = try room.addVictim()
            try room.change { _, engine in engine[victim].flags.insert(.monster) }
        }
        try room.change { world, engine in
            let laser = try world.spawn(in: &engine)
            engine[laser].state.origin = [32, 32, 32]
            world[laser].moveDirection = [1, 0, 0]
            try world.fireLaser(laser, in: &engine)
        }
    }

    @Test("B-7.4: a turret with an angle that no step changes goes on")
    func hugeAngle() async throws {
        let room = try await GameRoom()
        try room.change { world, engine in
            let turret = try world.spawn(in: &engine)
            engine[turret].state.angles = [1e30, -1e30, 0]
            world[turret].aimAngles = [-1e30, 1e30, 0]
            try world.aimTurret(turret, in: &engine)
        }
    }

    @Test("B-7.5: a name of the next map that is too long is ignored", arguments: [(63, true), (64, false)])
    func nextMap(length: Int, isKept: Bool) async throws {
        let name = String(repeating: "m", count: length)
        let room = try await GameRoom(world: ["nextmap": name])
        #expect(room.world.level.nextMap == (isKept ? name : ""))
        #expect(room.console.contains("The name of the next map is too long.") != isKept)
    }

    @Test("B-7.6: a trigger_hurt hurts everyone in it, each once in a pulse", arguments: [(0, 1), (16, 10)])
    func hurtField(flags: Int, frames: Int) async throws {
        let field = ["classname": "trigger_hurt", "model": "*1", "dmg": "7", "spawnflags": "\(flags)"]
        let room = try await GameRoom(entities: [field])
        let number = try #require(room.entity(ofClass: "trigger_hurt"))
        let victims = [try room.addVictim(), try room.addVictim()]
        for pulse in 1...3 {
            for _ in 0..<2 {
                for victim in victims {
                    try room.change { world, engine in
                        try world.touch(number, by: victim, contact: nil, in: &engine)
                    }
                }
            }
            for victim in victims { #expect(room.world[victim].health == 100 - 7 * Int32(pulse)) }
            try await room.run(frames: frames + 1)
        }
    }

    @Test(
        "B-7.7: a target_blaster shines as the map says, and its bolts are its own",
        arguments: [(0, EntityEffects.blaster), (1, EntityEffects.hyperblaster), (2, EntityEffects())])
    func mapBlaster(flags: Int, effects: EntityEffects) async throws {
        let room = try await GameRoom(entities: [["classname": "target_blaster", "spawnflags": "\(flags)"]])
        let number = try #require(room.entity(ofClass: "target_blaster"))
        try room.change { world, engine in
            engine[number].state.origin = [4, 32, 32]
            try world.use(number, by: nil, activator: nil, in: &engine)
        }
        let bolt = try #require(room.entity(ofClass: "bolt"))
        #expect(room.server.engine[bolt].state.effects == effects)
        let victim = try room.addVictim()
        try room.change { world, engine in try world.touch(bolt, by: victim, contact: nil, in: &engine) }
        #expect(room.world.causeOfDeath == .mapBlaster)
    }

    @Test("B-7.8: a trigger_gravity takes fractions")
    func gravity() async throws {
        let field = ["classname": "trigger_gravity", "model": "*1", "gravity": "0.5"]
        let room = try await GameRoom(entities: [field])
        let number = try #require(room.entity(ofClass: "trigger_gravity"))
        #expect(room.world[number].gravity == 0.5)
    }

    @Test("B-7.9: the small chunks of a barrel fly at the full speed")
    func barrel() async throws {
        /// Returns the speeds of the small chunks of an exploding barrel.
        func speeds(damage: Int32) async throws -> [SIMD3<Float>] {
            let room = try await GameRoom()
            return try room.change { world, engine in
                let barrel = try world.spawn(in: &engine)
                world[barrel].damage = damage
                try world.explodeBarrel(barrel, in: &engine)
                let model = engine.modelIndex(named: "models/objects/debris2/tris.md2")
                return (1..<engine.entityCount).compactMap { EntityNumber($0) }
                    .filter { engine[$0].isInUse && engine[$0].state.model == model }.map { world[$0].velocity }
            }
        }
        // The same numbers are drawn both times, so only the strength makes a difference.
        let weak = try await speeds(damage: 100)
        let strong = try await speeds(damage: 199)
        #expect(weak.count == 8)
        #expect(weak != strong)
    }
}
