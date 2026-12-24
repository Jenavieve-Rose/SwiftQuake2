// SPDX-License-Identifier: GPL-2.0-or-later
// The operator's part of the reference's hunt_script.c.
import Foundation
import Quake2Collision
import Quake2Commands
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport

@testable import Quake2Server

extension HuntedRun {
    /// The only player.
    private static let player = GameWorld.scripted

    // MARK: Who is there

    /// Returns the numbers of the entities behind the world.
    ///
    /// - Parameter server: The server.
    /// - Returns: The numbers.
    private func entities(on server: GameServer<OwnTextGame>) -> [EntityNumber] {
        (1..<max(1, server.engine.entityCount)).compactMap { EntityNumber($0) }
    }

    /// Returns whether an entity is a living monster (`is_living_monster`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - server: The server.
    /// - Returns: `true` if it is there, alive and solid.
    private func isLivingMonster(_ number: EntityNumber, on server: GameServer<OwnTextGame>) -> Bool {
        let entity = server.engine[number]
        return entity.isInUse && entity.flags.contains(.monster) && !entity.flags.contains(.deadMonster)
            && entity.solidity != .none
    }

    /// Returns one of the living monsters by chance (`draw_monster`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - generator: The source of the numbers.
    /// - Returns: The monster, or `nil` if there is none.
    private func drawMonster(
        on server: GameServer<OwnTextGame>, using generator: inout SeededGenerator
    ) -> EntityNumber? {
        let living = entities(on: server).filter { isLivingMonster($0, on: server) }
        return living.isEmpty ? nil : living[generator.number(below: living.count)]
    }

    /// Returns the first monster, alive or not (`first_monster`).
    ///
    /// - Parameter server: The server.
    /// - Returns: The monster, or `nil` if there is none.
    private func firstMonster(on server: GameServer<OwnTextGame>) -> EntityNumber? {
        entities(on: server).first { server.engine[$0].isInUse && server.engine[$0].flags.contains(.monster) }
    }

    /// Returns a living monster by chance, but never the first, who is a medic with work to do (`draw_fighter`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - generator: The source of the numbers.
    /// - Returns: The monster, or `nil`.
    private func drawFighter(
        on server: GameServer<OwnTextGame>, using generator: inout SeededGenerator
    ) -> EntityNumber? {
        let monster = drawMonster(on: server, using: &generator)
        return monster == firstMonster(on: server) ? nil : monster
    }

    /// Returns whom the player looks at, or may choose next.
    ///
    /// - Parameters:
    ///   - habit: What the player goes on doing.
    ///   - server: The server.
    /// - Returns: The monsters, with the angles that turn the player to them.
    func prey(of habit: PlayerHabit, on server: GameServer<OwnTextGame>) -> HunterScript.Prey {
        var prey = HunterScript.Prey()
        guard kind == .hunt || kind == .tour else { return prey }
        if habit.steps <= 0 { prey.nearest = nearestSeenMonster(on: server)?.index ?? 0 }
        let origin = server.engine[Self.player].state.origin
        let offsets = server.engine[player: Self.player]?.state.movement.angleOffsets ?? .zero
        for target in [prey.nearest, habit.target] where target != 0 {
            guard let number = EntityNumber(target), server.engine[number].isInUse else { continue }
            prey.angles[target] =
                PlayedRun.angles(from: origin, to: server.engine[number].state.origin) &- SIMD2(offsets.x, offsets.y)
        }
        return prey
    }

    /// Returns the nearest living monster that the player sees (`nearest_seen_monster`).
    ///
    /// - Parameter server: The server.
    /// - Returns: The monster, or `nil` if there is none.
    private func nearestSeenMonster(on server: GameServer<OwnTextGame>) -> EntityNumber? {
        let origin = server.engine[Self.player].state.origin
        var nearest: (number: EntityNumber, distance: Float)?
        for number in entities(on: server).dropFirst() where isLivingMonster(number, on: server) {
            let place = server.engine[number].state.origin
            let away = place - origin
            let distance = away.x * away.x + away.y * away.y + away.z * away.z
            if let nearest, distance >= nearest.distance { continue }
            let sight = TraceQuery(from: origin, to: place, box: .point, mask: .opaqueMask)
            if server.engine.trace(sight, passing: Self.player).trace.fraction < 1 { continue }
            nearest = (number, distance)
        }
        return nearest?.number
    }

    /// Returns whether the player has entered the game and lives (`is_playing`).
    ///
    /// - Parameter server: The server.
    /// - Returns: `true` if so.
    private func isPlaying(on server: GameServer<OwnTextGame>) -> Bool {
        server.engine.clients.first?.phase == .spawned
            && server.engine[player: Self.player]?.state.movement.kind == .normal
    }

    /// Puts the player beside a monster, as far away as there is room (`approach`).
    ///
    /// - Parameters:
    ///   - monster: The monster, or `nil` for none.
    ///   - degrees: In which direction of the monster.
    ///   - distance: How far away.
    ///   - server: The server.
    private func approach(
        _ monster: EntityNumber?, degrees: Int, distance: Int, on server: GameServer<OwnTextGame>
    ) {
        guard let monster, isPlaying(on: server) else { return }
        let radians = Double(degrees) * (Double.pi / 180)
        let origin = server.engine[monster].state.origin
        let end = SIMD3(
            Float(Double(origin.x) + cos(radians) * Double(distance)),
            Float(Double(origin.y) + sin(radians) * Double(distance)), origin.z + 8)
        let query = TraceQuery(from: origin, to: end, box: server.engine[Self.player].box, mask: .playerSolidMask)
        let trace = server.engine.trace(query, passing: monster).trace
        guard !trace.startsSolid, !trace.isAllSolid else { return }
        server.engine[Self.player].state.origin = trace.end
    }

    // MARK: What the operator does

    /// Does what the operator does before a step (`operate_hunt`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    ///   - generator: The source of the numbers.
    /// - Throws: An error if the server fails.
    mutating func operate(
        _ server: GameServer<OwnTextGame>, at step: Int, using generator: inout SeededGenerator
    ) async throws {
        switch kind {
        case .hunt: try await leadHunt(on: server, at: step, using: &generator)
        case .arena: try leadArena(on: server, at: step, using: &generator)
        case .brawl: try leadBrawl(on: server, at: step, using: &generator)
        case .tour: try leadTour(on: server, at: step, using: &generator)
        }
    }

    /// Puts the player near a monster by chance (`approach_someone`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - generator: The source of the numbers.
    private func approachSomeone(on server: GameServer<OwnTextGame>, using generator: inout SeededGenerator) {
        let monster = drawMonster(on: server, using: &generator)
        let degrees = generator.number(below: 360)
        let distance = 48 + generator.number(below: 600)
        approach(monster, degrees: degrees, distance: distance, on: server)
    }

    /// Leads a player through a retail map (`lead_hunt`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    ///   - generator: The source of the numbers.
    /// - Throws: An error if the server fails.
    private mutating func leadHunt(
        on server: GameServer<OwnTextGame>, at step: Int, using generator: inout SeededGenerator
    ) async throws {
        if generator.number(below: 40) == 0 { approachSomeone(on: server, using: &generator) }
        if generator.number(below: 60) == 0 { PlayedRun.moveSomeone(of: 1, on: server, using: &generator) }
        if step % 20 == 0, isPlaying(on: server) { try server.change { world, _ in world.heal(Self.player) } }
        // A player who dies begins again a little later.
        if server.engine.clients.first?.phase == .spawned,
            [.dead, .gib, .frozen].contains(server.engine[player: Self.player]?.state.movement.kind)
        {
            deadSteps += 1
        }
        guard deadSteps == 60 else { return }
        deadSteps = 0
        try await server.run(.map, CommandLine("map \(map)"))
    }

    /// Does what happens in each round of the arena (`lead_arena`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    ///   - generator: The source of the numbers.
    /// - Throws: An error if the game fails.
    private func leadArena(
        on server: GameServer<OwnTextGame>, at step: Int, using generator: inout SeededGenerator
    ) throws {
        let moment = step % HunterScript.round
        let monster = firstMonster(on: server)
        if moment % 10 == 0, isPlaying(on: server) { try server.change { world, _ in world.heal(Self.player) } }
        if moment == 40 { try setOffMonsters(on: server) }
        if (91..<340).contains(moment), moment % 20 == 12 {
            let choice = generator.number(below: 5)
            var degrees = generator.number(below: 360)
            if generator.number(below: 3) != 0, let monster {
                degrees = Int(server.engine[monster].state.angles.y)
            }
            approach(monster, degrees: degrees, distance: [50, 90, 200, 400, 700][choice], on: server)
        }
        guard let monster, isPlaying(on: server) else { return }
        if (240..<340).contains(moment), moment % 10 == 5 {
            let damage = 1 + generator.number(below: step / HunterScript.round % 2 != 0 ? 160 : 60)
            try strike(monster, by: Self.player, damage: damage, on: server)
        }
        if moment == 300 { try server.change { world, _ in world.weaken(monster, to: 40) } }
        if moment == 340 { try server.change { world, _ in world.weaken(monster, to: 5) } }
        if (341..<380).contains(moment), moment % 4 == 0 {
            try strike(monster, by: Self.player, damage: 20 + step / 4 % 20, on: server)
        }
        if moment == 385 { try strike(monster, by: Self.player, damage: 500, on: server) }
    }

    /// Sets off every monster, as a player.
    ///
    /// - Parameter server: The server.
    /// - Throws: An error if the game fails.
    private func setOffMonsters(on server: GameServer<OwnTextGame>) throws {
        for number in entities(on: server).dropFirst() where server.engine[number].flags.contains(.monster) {
            try server.change { world, engine in try world.setOff(number, by: Self.player, in: &engine) }
        }
    }

    /// Hurts an entity as another (`strike`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - attacker: Who does it.
    ///   - damage: How hard the hit is.
    ///   - server: The server.
    /// - Throws: An error if the game fails.
    private func strike(
        _ number: EntityNumber, by attacker: EntityNumber, damage: Int, on server: GameServer<OwnTextGame>
    ) throws {
        try server.change { world, engine in
            try world.strike(number, by: attacker, damage: Int32(damage), in: &engine)
        }
    }

    /// Turns monsters against each other (`lead_brawl`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    ///   - generator: The source of the numbers.
    /// - Throws: An error if the game fails.
    private func leadBrawl(
        on server: GameServer<OwnTextGame>, at step: Int, using generator: inout SeededGenerator
    ) throws {
        guard step >= 40 else { return }
        if step % 10 == 0, let one = drawMonster(on: server, using: &generator) {
            try server.change { world, _ in world.heal(one) }
        }
        // Every other 200 steps are quiet, so that the medic looks for the dead.
        guard step / 200 % 2 == 0 else { return }
        if step % 15 == 0 {
            let damage = 1 + generator.number(below: 30)
            let one = drawFighter(on: server, using: &generator)
            let other = drawFighter(on: server, using: &generator)
            if let one, let other { try strike(one, by: other, damage: damage, on: server) }
        }
        if step % 60 == 0 {
            let one = drawFighter(on: server, using: &generator)
            let other = drawFighter(on: server, using: &generator)
            guard let one, let other else { return }
            try server.change { world, _ in world.weaken(one, to: 1) }
            try strike(one, by: other, damage: 10, on: server)
        }
    }

    /// Leads a player through the maps of the first unit, there and back (`lead_tour`).
    ///
    /// - Parameters:
    ///   - server: The server.
    ///   - step: The step.
    ///   - generator: The source of the numbers.
    /// - Throws: An error if the game fails.
    private func leadTour(
        on server: GameServer<OwnTextGame>, at step: Int, using generator: inout SeededGenerator
    ) throws {
        let way = [
            "base2$", "base1$", "base2$", "base3$", "train$", "base3$", "base2$", "base1$", "base2$", "bunk1$",
        ]
        let leg = step / 400 - 1
        if generator.number(below: 60) == 0 { approachSomeone(on: server, using: &generator) }
        if step % 10 == 0, isPlaying(on: server) { try server.change { world, _ in world.heal(Self.player) } }
        guard step % 400 == 0, way.indices.contains(leg), isPlaying(on: server) else { return }
        try server.change { world, engine in try world.leave(for: way[leg], as: Self.player, in: &engine) }
    }
}
