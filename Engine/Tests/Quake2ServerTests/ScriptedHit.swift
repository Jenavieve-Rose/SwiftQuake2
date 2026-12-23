// SPDX-License-Identifier: GPL-2.0-or-later
// place_targets, draw_hit and hit of the reference's game_script.c and refgame.c.
import Quake2Foundation
import Quake2Networking
import Quake2Server
import Quake2TestSupport

@testable import Quake2Game

/// One hit, with who is hit and how that one is protected (`struct scripted_hit`).
struct ScriptedHit {
    /// 0 for the player, 1 for the monster, 2 for the thing.
    let target: Int

    /// 0 for the player, 1 for the world, 2 for the thing.
    let attacker: Int

    /// The health before.
    let health: Int32

    /// The weight.
    let mass: Int32

    /// God mode, power armour and the like.
    let flags: EntityFlags

    /// How the one who is hit moves.
    let movement: MovementKind

    /// How much of each kind of armour the player has.
    let armor: [Int32]

    /// The power armour.
    let power: PowerArmor

    /// The cells.
    let cells: Int32

    /// Whether the player can't be hurt.
    let isInvulnerable: Bool

    /// Where the one who is hit looks.
    let yaw: Float

    /// Where the hit goes.
    let direction: SIMD3<Float>

    /// Where it hits, from the middle.
    let point: SIMD3<Float>

    /// How the surface lies there.
    let normal: SIMD3<Float>

    /// How hard it is.
    let damage: Int32

    /// How hard it pushes.
    let knockback: Int32

    /// What kind of hit it is.
    let options: HitOptions

    /// What it comes from.
    let cause: CauseOfDeath

    /// Draws a hit (`draw_hit`).
    ///
    /// - Parameter generator: The seeded numbers.
    init(using generator: inout SeededGenerator) {
        target = generator.number(below: 3)
        let drawn = generator.number(below: 3)
        // How a monster dies, and how it turns on a player who hits it, comes in Phase 9.
        attacker = target == 1 && drawn == 0 ? 2 : drawn
        health = Int32(1 + generator.number(below: 300)) + (target == 1 ? 100_000 : 0)
        mass = Int32(1 + generator.number(below: 400))
        flags = EntityFlags(rawValue: [0, 0, 0x10, 0x800, 0x1000, 0x1000, 0x1000, 0x1010][generator.number(below: 8)])
        movement = [.none, .step, .toss, .bounce][generator.number(below: 4)]
        var armor: [Int32] = []
        for _ in 0..<3 {
            armor.append(generator.number(below: 3) != 0 ? 0 : Int32(generator.number(below: 200)))
        }
        self.armor = armor
        power = [.none, .screen, .shield][generator.number(below: 3)]
        cells = generator.number(below: 3) != 0 ? Int32(generator.number(below: 100)) : 0
        isInvulnerable = generator.number(below: 8) == 0
        yaw = generator.number(from: 0, to: 360)
        direction = generator.vector(from: -1, to: 1)
        point = generator.vector(from: -40, to: 40)
        normal = generator.vector(from: -1, to: 1)
        damage = Int32(generator.number(below: 200))
        knockback = Int32(generator.number(below: 300))
        options = HitOptions(rawValue: Int32(generator.number(below: 64)))
        cause = CauseOfDeath(rawValue: Int32(generator.number(below: 34)))
    }
}

extension GameWorld {
    /// Puts a monster and a thing beside the player (`place_targets`).
    ///
    /// - Parameter engine: The engine.
    /// - Returns: Both.
    /// - Throws: An error if the level is full.
    mutating func placeTargets(in engine: inout ServerEngine) throws -> (monster: EntityNumber, thing: EntityNumber) {
        let monster = try placeTarget("monster_test", at: 64, in: &engine)
        engine[monster].flags.insert(.monster)
        self[monster].pain = .added(AddedAction(1))
        return (monster, try placeTarget("thing", at: 128, in: &engine))
    }

    /// Puts something to hit beside the player (`place_target`).
    ///
    /// - Parameters:
    ///   - name: Its class name.
    ///   - distance: How far away it is.
    ///   - engine: The engine.
    /// - Returns: The entity.
    /// - Throws: An error if the level is full.
    private mutating func placeTarget(
        _ name: String, at distance: Float, in engine: inout ServerEngine
    ) throws -> EntityNumber {
        let target = try spawn(in: &engine)
        self[target].className = name
        engine[target].state.origin = engine[Self.scripted].state.origin + SIMD3(distance, 0, 0)
        engine[target].box = BoundingBox(from: SIMD3(-16, -16, -24), to: SIMD3(16, 16, 32))
        self[target].vulnerability = .hurt
        self[target].death = .added(AddedAction(1))
        engine.link(target)
        return target
    }

    /// Hits the player, the monster or the thing (`hit`).
    ///
    /// - Parameters:
    ///   - hit: The hit.
    ///   - targets: The monster and the thing.
    ///   - engine: The engine.
    /// - Throws: An error if the level ends.
    mutating func deal(
        _ hit: ScriptedHit, to targets: (monster: EntityNumber, thing: EntityNumber), in engine: inout ServerEngine
    ) throws {
        let player = Self.scripted
        let target = [player, targets.monster, targets.thing][hit.target]
        let attacker = [player, .world, targets.thing][hit.attacker]
        self[target].health = hit.health
        self[target].mass = hit.mass
        self[target].flags = hit.flags
        self[target].movement = hit.movement
        engine[target].state.angles.y = hit.yaw
        self[target].powerArmorGlowEnd = 0
        self[target].velocity = .zero
        self[target].monster.powerArmor = hit.power
        self[target].monster.powerArmorCharge = hit.cells
        let amounts: [(String, Int32)] = [
            ("Jacket Armor", hit.armor[0]), ("Combat Armor", hit.armor[1]), ("Body Armor", hit.armor[2]),
            ("Power Screen", hit.power == .screen ? 1 : 0), ("Power Shield", hit.power == .shield ? 1 : 0),
            ("Cells", hit.cells),
        ]
        for (name, amount) in amounts {
            guard let item = items.index(named: name) else { continue }
            self[player: player]?.belongings[item] = amount
        }
        let end = hit.isInvulnerable ? Float(level.frameNumber + 1) : 0
        self[player: player]?.invulnerabilityEnd = end
        let blow = Hit(
            from: attacker, at: hit.point + engine[target].state.origin, along: hit.direction, normal: hit.normal,
            damage: hit.damage, knockback: hit.knockback, options: hit.options, cause: hit.cause)
        try hurt(target, by: blow, in: &engine)
    }
}
