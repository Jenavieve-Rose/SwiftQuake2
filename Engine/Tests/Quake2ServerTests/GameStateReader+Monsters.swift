// SPDX-License-Identifier: GPL-2.0-or-later
// reference_monster_state and reference_alarm_state of the reference's game_state.c.
import Quake2Foundation
import Quake2Networking

@testable import Quake2Game
@testable import Quake2Server

extension GameStateReader {
    /// Adds what an entity keeps as a monster (`reference_monster_state`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - world: The game's state.
    mutating func readMonster(_ number: EntityNumber, of world: GameWorld) {
        let monster = world[number].monster
        let frames = world.monster(number).flatMap { Self.frames(of: number, as: $0, in: world) }
        add("light_level", world[number].lightLevel)
        add("show_hostile", Float(monster.alarmEnd))
        add("move.first", frames.map { Int($0.lowerBound) } ?? -1)
        add("move.last", frames.map { Int($0.upperBound) } ?? -1)
        add("nextframe", Int(monster.nextFrame))
        add("scale", monster.scale)
        add("idle_time", monster.nextIdleSound)
        add("saved_goal", monster.savedGoal)
        add("search_time", monster.searchEnd)
        add("trail_time", monster.trailTime)
        add("last_sighting", monster.lastSighting)
        add("attack_state", monster.attackStyle.rawValue)
        add("lefty", monster.circlesLeft ? 1 : 0)
        add("attack_finished", monster.nextAttack)
        add("monster.linkcount", monster.linkCount)
    }

    /// Returns the frames of a monster's move.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - kind: Its behaviour.
    ///   - world: The game's state.
    /// - Returns: The first and the last frame, or `nil` if it has no move.
    private static func frames<Kind: Monster>(
        of number: EntityNumber, as kind: Kind.Type, in world: GameWorld
    ) -> ClosedRange<UInt16>? {
        kind.move(of: number, world: world).map { kind.pictures(of: $0).frames }
    }

    /// Adds whom the monsters see and hear (`reference_alarm_state`).
    ///
    /// - Parameters:
    ///   - level: The level.
    ///   - engine: The engine with the entities.
    mutating func readAlarm(of level: LevelState, in engine: ServerEngine) {
        add("sight_client", level.sightClient, in: engine)
        // The game doesn't read an older one, which can point at whatever has the place by now.
        add("sight_entity", level.alarm.frame >= level.frameNumber - 1 ? level.alarm.source : nil, in: engine)
        add("sight_entity_framenum", level.alarm.frame)
        add("sound_entity", level.noise.source, in: engine)
        add("sound_entity_framenum", level.noise.frame)
        add("sound2_entity", level.impactNoise.source, in: engine)
        add("sound2_entity_framenum", level.impactNoise.frame)
    }
}
