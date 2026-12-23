// SPDX-License-Identifier: GPL-2.0-or-later
// ClientObituary, IsFemale and IsNeutral of id's game/p_client.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// How a message speaks of a player.
    private enum Gender {
        /// As of a woman.
        case female

        /// As of a man.
        case male

        /// As of a thing.
        case neutral

        /// Creates the gender from a player's settings.
        ///
        /// - Parameter setting: The setting `gender`, of which the first letter counts.
        init(setting: String) {
            switch setting.first {
            case "f", "F": self = .female
            case "m", "M": self = .male
            default: self = .neutral
            }
        }

        /// The word before something that belongs to the player.
        var possessive: String {
            switch self {
            case .female: "her"
            case .male: "his"
            case .neutral: "its"
            }
        }

        /// The word for the player as the target of the player's own deed.
        var reflexive: String {
            switch self {
            case .female: "herself"
            case .male: "himself"
            case .neutral: "itself"
            }
        }
    }

    /// The words between the names of the dead and the killer, and those after the killer's name.
    private static let kills: [CauseOfDeath: (verb: String, weapon: String)] = [
        .blaster: ("was blasted by", ""),
        .shotgun: ("was gunned down by", ""),
        .superShotgun: ("was blown away by", "'s super shotgun"),
        .machineGun: ("was machinegunned by", ""),
        .chaingun: ("was cut in half by", "'s chaingun"),
        .grenade: ("was popped by", "'s grenade"),
        .grenadeSplash: ("was shredded by", "'s shrapnel"),
        .rocket: ("ate", "'s rocket"),
        .rocketSplash: ("almost dodged", "'s rocket"),
        .hyperblaster: ("was melted by", "'s hyperblaster"),
        .railgun: ("was railed by", ""),
        .bfgLaser: ("saw the pretty lights from", "'s BFG"),
        .bfgBlast: ("was disintegrated by", "'s BFG blast"),
        .bfgEffect: ("couldn't hide from", "'s BFG"),
        .handGrenade: ("caught", "'s handgrenade"),
        .handGrenadeSplash: ("didn't see", "'s handgrenade"),
        .heldGrenade: ("feels", "'s pain"),
        .telefrag: ("tried to invade", "'s personal space"),
    ]

    /// What is said of those who died without a killer.
    private static let accidents: [CauseOfDeath: String] = [
        .suicide: "suicides", .falling: "cratered", .crush: "was squished", .water: "sank like a rock",
        .slime: "melted", .lava: "does a back flip into the lava", .explosive: "blew up", .barrel: "blew up",
        .exit: "found a way out", .laser: "saw the light", .mapBlaster: "got blasted",
        .bomb: "was in the wrong place", .splash: "was in the wrong place", .trigger: "was in the wrong place",
    ]

    /// Tells everyone how a player died, and counts the points (`ClientObituary`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - hit: The hit.
    ///   - engine: What the game can ask of the server.
    mutating func announceDeath(of player: EntityNumber, by hit: Hit, in engine: inout some GameEngine) {
        guard let belongings = self[player: player]?.belongings else { return }
        let killer = hit.attacker.flatMap { isPlayer($0) ? $0 : nil }
        if engine.isCooperative, killer != nil { causeOfDeath.isFriendlyFire = true }
        let isTeammate = causeOfDeath.isFriendlyFire
        var cause = causeOfDeath
        cause.isFriendlyFire = false
        guard engine.isDeathmatch || engine.isCooperative else {
            engine.broadcast("\(belongings.name) died.\n", level: .medium)
            return
        }
        var accident = Self.accidents[cause]
        if hit.attacker == player {
            accident = mishap(cause, Gender(setting: belongings.userInfo["gender"] ?? ""))
        }
        if let accident {
            engine.broadcast("\(belongings.name) \(accident).\n", level: .medium)
            if engine.isDeathmatch { self[player: player]?.visit.score -= 1 }
            self[player].enemy = nil
            return
        }
        self[player].enemy = hit.attacker.map { engine.reference(to: $0) }
        if let killer, let words = Self.kills[cause] {
            let name = self[player: killer]?.belongings.name ?? ""
            engine.broadcast("\(belongings.name) \(words.verb) \(name)\(words.weapon)\n", level: .medium)
            if engine.isDeathmatch { self[player: killer]?.visit.score += isTeammate ? -1 : 1 }
            return
        }
        engine.broadcast("\(belongings.name) died.\n", level: .medium)
        if engine.isDeathmatch { self[player: player]?.visit.score -= 1 }
    }

    /// Returns what is said of a player killed by the player's own weapon.
    ///
    /// - Parameters:
    ///   - cause: The weapon.
    ///   - gender: How to speak of the player.
    /// - Returns: The words after the player's name.
    private func mishap(_ cause: CauseOfDeath, _ gender: Gender) -> String {
        switch cause {
        case .heldGrenade: "tried to put the pin back in"
        case .handGrenadeSplash, .grenadeSplash: "tripped on \(gender.possessive) own grenade"
        case .rocketSplash: "blew \(gender.reflexive) up"
        case .bfgBlast: "should have used a smaller gun"
        default: "killed \(gender.reflexive)"
        }
    }
}
