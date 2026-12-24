// SPDX-License-Identifier: GPL-2.0-or-later
// The client's part of the reference's hunt_script.c.
import Quake2Collision
import Quake2Foundation
import Quake2TestSupport

/// What a player among monsters does in a step.
///
/// Every number is drawn in the order in which the reference draws it.
///
/// ```swift
/// let script = HunterScript(kind: .hunt, step: 12, prey: HunterScript.Prey())
/// if let text = script.command(using: &generator) { type(text) }
/// ```
struct HunterScript {
    /// The kinds of play (`PLAY_HUNT` to `PLAY_TOUR`).
    enum Kind {
        /// A player goes through a retail map, fights, and is put near one monster after the other.
        case hunt

        /// A monster is alone with the player.
        case arena

        /// Several monsters fight each other.
        case brawl

        /// A player goes through the maps of a unit and back.
        case tour
    }

    /// The monsters that the player looks at.
    struct Prey {
        /// The nearest living monster that the player sees, as an entity's number, or 0.
        var nearest = 0

        /// The up and left angle that turns the player to an entity, by the entities' numbers.
        var angles: [Int: SIMD2<Int16>] = [:]
    }

    /// The kind.
    let kind: Kind

    /// The step, from 1.
    let step: Int

    /// Whom the player looks at.
    let prey: Prey

    /// How many steps a round of the arena has (`ARENA_ROUND`).
    static let round = 400

    /// The names of the weapons.
    private static let weapons = [
        "Blaster", "Shotgun", "Super Shotgun", "Machinegun", "Chaingun", "Grenades", "Grenade Launcher",
        "Rocket Launcher", "HyperBlaster", "Railgun", "BFG10K",
    ]

    /// What the player types.
    private static let typed = [
        "give all", "give all", "give ammo", "give weapons", "give Shells 20", "give Quad Damage", "use Quad Damage",
        "give Silencer", "use Silencer", "give Power Shield", "use Power Shield", "give Invulnerability",
        "use Invulnerability", "inven", "invnext", "invuse", "weapprev", "weapnext", "drop Shells", "wave 0", "help",
    ]

    /// Returns what the player types (`draw_hunter_command`).
    ///
    /// - Parameter generator: The source of the numbers.
    /// - Returns: The command, or `nil` for none in this step.
    func command(using generator: inout SeededGenerator) -> String? {
        let moment = step % Self.round
        switch kind {
        case .arena: return moment == 25 || moment == 90 ? "notarget" : nil
        case .brawl: return step == 25 ? "notarget" : nil
        case .hunt where step == 3000 || step == 3300: return "notarget"
        default: break
        }
        guard generator.number(below: 25) == 0 else { return nil }
        guard generator.number(below: 3) == 0 else { return Self.weapon(using: &generator) }
        return Self.typed[generator.number(below: Self.typed.count)]
    }

    /// Returns the command that takes a weapon.
    ///
    /// - Parameter generator: The source of the numbers.
    /// - Returns: The command.
    private static func weapon(using generator: inout SeededGenerator) -> String {
        "use \(weapons[generator.number(below: weapons.count)])"
    }

    /// Returns the player's next movement (`draw_hunter_move`).
    ///
    /// - Parameters:
    ///   - habit: What the player goes on doing.
    ///   - generator: The source of the numbers.
    /// - Returns: The movement.
    func move(habit: inout PlayerHabit, using generator: inout SeededGenerator) -> UserCommand {
        if kind == .arena || kind == .brawl {
            var next = UserCommand()
            next.milliseconds = ScriptedConditions.step
            // The shot is heard.
            if kind == .arena, (93..<96).contains(step % Self.round) { next.buttons = 129 }
            return next
        }
        if habit.steps <= 0 { habit = drawHabit(using: &generator) } else { habit.steps -= 1 }
        var next = habit.move
        next.angles.x = Int16(generator.number(below: 8192) - 4096)
        next.angles.y = Int16(generator.number(below: 65536) - 32768)
        if habit.target != 0, let angles = prey.angles[habit.target] {
            next.angles.x = angles.x
            next.angles.y = angles.y
        }
        if next.buttons != 0 { next.buttons |= 128 }
        return next
    }

    /// Draws a new habit.
    ///
    /// - Parameter generator: The source of the numbers.
    /// - Returns: The habit.
    private func drawHabit(using generator: inout SeededGenerator) -> PlayerHabit {
        var habit = PlayerHabit()
        habit.move.milliseconds = ScriptedConditions.step
        habit.steps = 1 + generator.number(below: 20)
        habit.move.forward = Int16(generator.number(below: 4) * 200 - 200)
        habit.move.side = Int16(generator.number(below: 3) * 200 - 200)
        habit.move.up = generator.number(below: 5) == 0 ? 200 : 0
        if generator.number(below: 9) == 0 { habit.move.up = -200 }
        habit.move.buttons = generator.number(below: 3) != 0 ? 1 : 0
        if generator.number(below: 4) == 0 { habit.move.buttons |= 2 }
        habit.target = generator.number(below: 5) != 0 ? prey.nearest : 0
        return habit
    }
}
