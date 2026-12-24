// SPDX-License-Identifier: GPL-2.0-or-later
// The reference's play_script.c.
import Foundation
import Quake2Collision
import Quake2Networking
import Quake2TestSupport

/// What a client goes on doing for some steps.
struct PlayerHabit {
    /// How many steps are left.
    var steps = 0

    /// The movement without its direction.
    var move = UserCommand()

    /// Whether the client looks at the nearest other player.
    var aims = false

    /// The monster that the client looks at, as an entity's number, or 0.
    var target = 0
}

/// What the clients do in a step when they play id's own game.
///
/// The run makes a new value for each step, with where everyone is.
///
/// ```swift
/// let script = PlayerScript(kind: .frags, step: 12, aims: [:])
/// if let text = script.command(of: 0, using: &generator) { type(text) }
/// ```
struct PlayerScript {
    /// The kinds of play (`PLAY_`).
    enum Kind {
        /// One player runs through a map.
        case alone

        /// Players fight each other.
        case frags

        /// One player fires every weapon at another and at the wall.
        case armoury

        /// Players go through a map together.
        case together

        /// Players talk, watch, leave and come back.
        case chat

        /// Players fight in water, slime and lava, with little ammunition.
        case wet

        /// Players begin a map of another unit together, die and go to the next.
        case guests

        /// A player among monsters does what a ``HunterScript`` says.
        case hunted
    }

    /// The kind.
    let kind: Kind

    /// The step, from 1.
    let step: Int

    /// The up and left angle that turns each client to the nearest other player, by the clients' numbers.
    let aims: [Int: SIMD2<Int16>]

    /// What the player does among monsters, or `nil` without them.
    var hunter: HunterScript?

    /// Creates the script of a step without monsters.
    ///
    /// - Parameters:
    ///   - kind: The kind.
    ///   - step: The step, from 1.
    ///   - aims: The up and left angle that turns each client to the nearest other player.
    init(kind: Kind, step: Int, aims: [Int: SIMD2<Int16>]) {
        self.kind = kind
        self.step = step
        self.aims = aims
    }

    /// Creates the script of a step among monsters.
    ///
    /// - Parameter hunter: What the player does.
    init(hunter: HunterScript) {
        self.init(kind: .hunted, step: hunter.step, aims: [:])
        self.hunter = hunter
    }

    /// How many steps each weapon gets in the armoury.
    static let round = 80

    /// Which time through all the weapons the player of the armoury fires at the floor, without letting go.
    private static let selfCycle = 3

    /// The names of the weapons.
    private static let weapons = [
        "Blaster", "Shotgun", "Super Shotgun", "Machinegun", "Chaingun", "Grenades", "Grenade Launcher",
        "Rocket Launcher", "HyperBlaster", "Railgun", "BFG10K",
    ]

    /// What a player types who is in the middle of a game.
    private static let typed = [
        "give all", "give all", "give all", "give health 100", "give health 100", "give health", "give weapons",
        "give ammo", "give armor", "give Shells 20", "give Power Shield", "give Quad Damage", "give Invulnerability",
        "give Silencer", "give Rebreather", "give Environment Suit", "give Jacket Armor", "give Nothing", "god",
        "noclip", "notarget", "use Quad Damage", "use Invulnerability", "use Silencer", "use Rebreather",
        "use Environment Suit", "use Power Shield", "use Power Screen", "use Data CD", "use Nothing", "use", "inven",
        "inven", "invnext", "invprev", "invnextw", "invprevw", "invnextp", "invprevp", "invuse", "invdrop",
        "weapprev", "weapnext", "weaplast", "drop Shells", "drop Shotgun", "drop Chaingun", "drop Railgun",
        "drop Blaster", "drop Nothing", "help", "help", "score", "score", "putaway", "wave 0", "wave 1", "wave 2",
        "wave 3", "wave 4", "kill", "players", "playerlist", "chasenext", "nothing at all",
    ]

    /// What a player types who mostly talks.
    private static let said = [
        "say hello there", "say hello there", "say \"in quotes\"", "say", "say_team to the flag",
        "say_team \"to us\"", "one two three", "players", "playerlist", "score", "kill", "disconnect", "invnext",
        "invprev", "wave 1",
        "say a long text that goes on and on, far beyond what fits into one line of the screen, so that the game "
            + "has to cut it off somewhere after a hundred and fifty characters, which is here",
    ]

    /// Returns a player's settings (`draw_settings`).
    ///
    /// - Parameters:
    ///   - number: The client's number.
    ///   - generator: The source of the numbers.
    /// - Returns: The settings as an info string.
    func settings(of number: Int, using generator: inout SeededGenerator) -> String {
        let version = generator.number(below: 10)
        let skin = generator.number(below: 4)
        let hand = generator.number(below: 3)
        let fieldOfView = generator.number(below: 200)
        let wish = ["1", "sesame", "0", "0", "0", "0"][generator.number(below: 6)]
        let password = generator.number(below: 3)
        let skins = ["male/grunt", "female/athena", "male/sniper", "cyborg/oni911"]
        let gender = ["male", "female", "none"][version % 3]
        var text = "\\gender\\\(gender)\\name\\player\(number)_\(version)\\skin\\\(skins[skin])\\hand\\\(hand)"
        text += "\\fov\\\(fieldOfView)\\rate\\25000\\msg\\\(kind == .chat ? version % 4 : 0)"
        if kind == .frags || kind == .chat { text += "\\spectator\\\(wish)" }
        if kind == .chat { text += ["", "\\password\\sesame", "\\password\\wrong"][password] }
        return text
    }

    /// Returns what a client types (`draw_command`).
    ///
    /// - Parameters:
    ///   - number: The client's number.
    ///   - generator: The source of the numbers.
    /// - Returns: The command, or `nil` for none in this step.
    func command(of number: Int, using generator: inout SeededGenerator) -> String? {
        if let hunter { return hunter.command(using: &generator) }
        if kind == .armoury { return armouryCommand(of: number) }
        if kind == .guests, step == 570 { return "kill" }
        guard generator.number(below: kind == .chat ? 6 : 10) == 0 else { return nil }
        if kind == .chat { return Self.said[generator.number(below: Self.said.count)] }
        if generator.number(below: 3) == 0 { return "use \(Self.weapons[generator.number(below: Self.weapons.count)])" }
        let text = Self.typed[generator.number(below: Self.typed.count)]
        // Without ammunition they run out of it.
        return kind == .wet && (text == "give all" || text == "give ammo") ? "give weapons" : text
    }

    /// Returns what a client types in the armoury.
    ///
    /// - Parameter number: The client's number. Only the first one fires.
    /// - Returns: The command, or `nil`.
    private func armouryCommand(of number: Int) -> String? {
        let round = step / Self.round
        let count = Self.weapons.count
        switch step % Self.round {
        case 3 where number != 0: return "give Quad Damage"
        case 6 where number != 0: return "use Quad Damage"
        case 30 where number != 0: return "give health 5"
        case 1 where number == 0: return "give all"
        case 7 where number == 0 && round / count == Self.selfCycle: return "give health 5"
        case 3 where number == 0: return "use \(Self.weapons[round % count])"
        case 5 where number == 0 && round / count % 3 == 1: return "use Quad Damage"
        case 5 where number == 0 && round / count % 3 == 2: return "use Silencer"
        default: return nil
        }
    }

    /// Returns a client's next movement (`draw_move`).
    ///
    /// - Parameters:
    ///   - number: The client's number.
    ///   - habit: What the client goes on doing.
    ///   - generator: The source of the numbers.
    /// - Returns: The movement.
    func move(of number: Int, habit: inout PlayerHabit, using generator: inout SeededGenerator) -> UserCommand {
        if let hunter { return hunter.move(habit: &habit, using: &generator) }
        if kind == .armoury { return armouryMove(of: number) }
        if habit.steps <= 0 { habit = drawHabit(using: &generator) } else { habit.steps -= 1 }
        var next = habit.move
        next.angles.x = Int16(generator.number(below: 8192) - 4096)
        next.angles.y = Int16(generator.number(below: 65536) - 32768)
        if habit.aims { aim(number, &next) }
        if next.buttons != 0 { next.buttons |= 128 }
        return next
    }

    /// Returns a client's next movement in the armoury.
    ///
    /// - Parameter number: The client's number.
    /// - Returns: The movement.
    private func armouryMove(of number: Int) -> UserCommand {
        var next = UserCommand()
        next.milliseconds = ScriptedConditions.step
        let moment = step % Self.round
        guard number == 0 else {
            // The other one comes back to life.
            next.buttons = moment < 2 ? 1 : 0
            return next
        }
        next.buttons = (11..<70).contains(moment) ? 1 : 0
        aim(number, &next)
        if step / Self.round / Self.weapons.count == Self.selfCycle {
            next.buttons = moment > 10 || moment < 2 ? 1 : 0
            next.angles.x &+= 16000
        } else if step / Self.round % 2 != 0 {
            next.angles.y &+= 16384
        }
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
        habit.aims = generator.number(below: 3) != 0
        if kind == .wet, habit.move.forward == 0 {
            // The player stays, and drowns.
            habit.steps = 300
            habit.move.side = 0
            habit.move.up = -200
        }
        return habit
    }

    /// Turns a movement to the nearest other player.
    ///
    /// - Parameters:
    ///   - number: The client's number.
    ///   - next: The movement.
    private func aim(_ number: Int, _ next: inout UserCommand) {
        guard let angles = aims[number] else { return }
        next.angles.x = angles.x
        next.angles.y = angles.y
    }
}
