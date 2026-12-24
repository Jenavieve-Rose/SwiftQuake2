// SPDX-License-Identifier: GPL-2.0-or-later
// What the reference's game_state.c and refgame.c tell of id's game, in the same order.
import Quake2Collision
import Quake2Foundation
import Quake2Game
import Quake2Networking
import Quake2TestSupport

@testable import Quake2Server

/// A digest of everything that a game knows, value by value.
///
/// ```swift
/// var reader = GameStateReader()
/// reader.read(world, in: engine)
/// #expect(reader.digest.text == row[5])
/// ```
struct GameStateReader {
    /// The digest.
    var digest = CaptureDigest()

    /// How many entities are in use.
    private(set) var usedCount = 0

    /// Every value as text, with the names of id's fields, or `nil` if no one asks for it.
    private(set) var listing: String?

    /// What each line of the listing begins with.
    var label: String

    /// Whether to add all that the game keeps of its players, and not only what items and hits change.
    var tellsPlayers = false

    /// Whether to add what the monsters keep to themselves.
    var tellsMonsters = false

    /// Creates a reader.
    ///
    /// - Parameters:
    ///   - label: What each line of the listing begins with.
    ///   - isListing: Whether to keep every value as text.
    ///   - tellsMonsters: Whether to add what the monsters keep to themselves.
    init(label: String = "", isListing: Bool = false, tellsMonsters: Bool = false) {
        self.tellsMonsters = tellsMonsters
        self.label = label
        listing = isListing ? "" : nil
    }

    // MARK: Values

    /// Adds the start of a line to the listing, if there is one.
    ///
    /// - Parameter text: What follows the label.
    private mutating func list(_ text: String) {
        let line = label + text
        listing?.append(line)
    }

    /// Adds a whole number.
    ///
    /// - Parameters:
    ///   - name: The name of id's field.
    ///   - value: The number.
    mutating func add(_ name: String, _ value: Int32) {
        digest.add(value)
        listing?.append(" \(name)=\(value)")
    }

    /// Adds a whole number.
    ///
    /// - Parameters:
    ///   - name: The name of id's field.
    ///   - value: The number.
    mutating func add(_ name: String, _ value: Int) {
        add(name, Int32(truncatingIfNeeded: value))
    }

    /// Adds a number.
    ///
    /// - Parameters:
    ///   - name: The name of id's field.
    ///   - value: The number.
    mutating func add(_ name: String, _ value: Float) {
        digest.add(value)
        listing?.append(" \(name)=x\(String(value.bitPattern, radix: 16))")
    }

    /// Adds three numbers.
    ///
    /// - Parameters:
    ///   - name: The name of id's field.
    ///   - value: The numbers.
    mutating func add(_ name: String, _ value: SIMD3<Float>) {
        for axis in 0..<3 { add(name, value[axis]) }
    }

    /// Adds a text.
    ///
    /// - Parameters:
    ///   - name: The name of id's field.
    ///   - value: The text, or `nil` if there is none.
    mutating func add(_ name: String, _ value: String?) {
        let bytes = value?.latin1Bytes
        digest.add(bytes?.count ?? -1)
        digest.add(bytes ?? [])
        if let value { listing?.append(" \(name)=" + value.replacing("\n", with: "/")) }
    }

    /// Adds whether there is an action.
    ///
    /// - Parameters:
    ///   - name: The name of id's field.
    ///   - action: The action.
    mutating func add<Action>(action name: String, _ action: Action?) {
        add(name, action == nil ? 0 : 1)
    }

    /// Adds another entity.
    ///
    /// - Parameters:
    ///   - name: The name of id's field.
    ///   - reference: The entity.
    ///   - engine: The engine with the entities.
    mutating func add(_ name: String, _ reference: EntityReference?, in engine: ServerEngine) {
        let number = engine.entity(reference).flatMap { engine[$0].isInUse ? $0.index : nil }
        add(name, number ?? -1)
    }

    // MARK: The state

    /// Adds the level and every entity.
    ///
    /// - Parameters:
    ///   - world: The game's state.
    ///   - engine: The engine with the entities.
    mutating func read(_ world: GameWorld, in engine: ServerEngine) {
        list(" level")
        readLevel(world)
        if tellsMonsters { readAlarm(of: world.level, in: engine) }
        listing?.append("\n")
        for index in 0..<engine.entityCount {
            guard let number = EntityNumber(index) else { continue }
            digest.add(engine[number].isInUse)
            guard engine[number].isInUse else { continue }
            usedCount += 1
            list(" \(index)")
            read(engine[number], in: engine)
            let entity = world[number]
            readKeys(of: entity)
            readActions(of: entity, isPlayer: world[player: number] != nil)
            readMovement(of: entity, in: engine)
            read(entity.mover)
            readHarm(of: entity)
            readOthers(of: entity, in: engine)
            readNumbers(of: entity)
            if let player = world[player: number], let state = engine[player: number]?.state {
                read(player, state)
                if tellsPlayers { readRest(of: player, state, at: entity.teleportTime, in: engine) }
            } else if tellsPlayers {
                add("teleport_time", entity.teleportTime)
            }
            if tellsMonsters { readMonster(number, of: world) }
            listing?.append("\n")
        }
    }

    /// Adds the texts of the level.
    ///
    /// - Parameter engine: The engine with the texts.
    mutating func readConfigStrings(of engine: ServerEngine) {
        for index in 0..<ConfigStringIndex.count where !(6..<29).contains(index) && index != 31 {
            guard let place = ConfigStringIndex(rawValue: index) else { continue }
            let text = engine.configStrings[place]
            guard !text.isEmpty else { continue }
            digest.add(index)
            digest.add(text.latin1Bytes)
            list(" config \(index) \(text)\n")
        }
    }

    /// Adds what the server sent.
    ///
    /// - Parameter bytes: The bytes.
    mutating func readSent(_ bytes: [UInt8]) {
        digest.add(bytes)
        if listing != nil { list(" sent \(bytes.hexadecimal)\n") }
    }

    /// Adds the level.
    ///
    /// - Parameter world: The game's state.
    private mutating func readLevel(_ world: GameWorld) {
        add("framenum", world.level.frameNumber)
        add("time", world.level.time)
        add("level_name", world.level.title)
        add("mapname", world.level.mapName)
        add("nextmap", world.level.nextMap)
        add("intermissiontime", world.level.intermissionStart)
        add("changemap", world.level.exitMap)
        add("exitintermission", world.level.leavesIntermission ? 1 : 0)
        add("pic_health", Int(world.level.healthPicture))
        add("total_secrets", world.level.secretCount)
        add("found_secrets", world.level.foundSecretCount)
        add("total_goals", world.level.goalCount)
        add("found_goals", world.level.reachedGoalCount)
        add("total_monsters", world.level.monsterCount)
        add("killed_monsters", world.level.killedMonsterCount)
        add("power_cubes", world.level.powerCubeCount)
        add("helpmessage1", world.session.primaryObjective)
        add("helpmessage2", world.session.secondaryObjective)
        add("helpchanged", world.session.objectiveChangeCount)
        add("spawnpoint", world.session.spawnPoint)
        add("serverflags", world.session.crossLevelFlags)
    }
}
