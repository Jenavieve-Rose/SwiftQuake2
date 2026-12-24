// SPDX-License-Identifier: GPL-2.0-or-later
// Calls the functions that id's game stores in spawns of g_spawn.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Makes an entity one of the kinds of the base game.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: The kind.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func spawn(
        _ number: EntityNumber, _ kind: SpawnClass, in engine: inout some GameEngine
    ) throws(EngineError) {
        if kind.isMonster {
            if engine.isDeathmatch || !hasMonsters {
                free(number, in: &engine)
            } else {
                try spawnMonster(number, kind, in: &engine)
            }
        } else if kind.rawValue.hasPrefix("func_") {
            try spawnBrushEntity(number, kind, in: &engine)
        } else if kind.rawValue.hasPrefix("trigger_") {
            try spawnTriggerEntity(number, kind, in: &engine)
        } else if kind.rawValue.hasPrefix("target_") {
            try spawnTargetEntity(number, kind, in: &engine)
        } else {
            try spawnOtherEntity(number, kind, in: &engine)
        }
    }

    /// Makes a brush model that moves or does something else.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: The kind.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func spawnBrushEntity(
        _ number: EntityNumber, _ kind: SpawnClass, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch kind {
        case .funcPlat: try spawnPlatform(number, in: &engine)
        case .funcButton: try spawnButton(number, in: &engine)
        case .funcDoor: try spawnDoor(number, in: &engine)
        case .funcDoorSecret: try spawnSecretDoor(number, in: &engine)
        case .funcDoorRotating: try spawnTurningDoor(number, in: &engine)
        case .funcRotating: try spawnRotating(number, in: &engine)
        case .funcTrain: try spawnTrain(number, in: &engine)
        case .funcWater: try spawnWater(number, in: &engine)
        case .funcConveyor: try spawnConveyor(number, in: &engine)
        case .funcAreaportal:
            self[number].use = .areaPortal
            self[number].count = 0
        case .funcClock: spawnClock(number, in: &engine)
        case .funcWall: try spawnWall(number, in: &engine)
        case .funcObject: try spawnObject(number, in: &engine)
        case .funcTimer: spawnTimer(number, in: &engine)
        case .funcExplosive: try spawnExplosive(number, in: &engine)
        case .funcKillbox: try spawnKillBox(number, in: &engine)
        case .funcGroup: free(number, in: &engine)
        default: assertionFailure("\(kind) has no handler")
        }
    }

    /// Makes a trigger.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: The kind.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func spawnTriggerEntity(
        _ number: EntityNumber, _ kind: SpawnClass, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch kind {
        case .triggerAlways: try spawnImmediateTrigger(number, in: &engine)
        case .triggerOnce: try spawnSingleTrigger(number, in: &engine)
        case .triggerMultiple: try spawnTrigger(number, in: &engine)
        case .triggerRelay: self[number].use = .relay
        case .triggerPush: try spawnPushField(number, in: &engine)
        case .triggerHurt: try spawnHurtField(number, in: &engine)
        case .triggerKey: spawnKeyTrigger(number, in: &engine)
        case .triggerCounter: spawnCounter(number)
        case .triggerElevator: planNextFrame(.elevatorFind, for: number)
        case .triggerGravity: try spawnGravityField(number, in: &engine)
        case .triggerMonsterjump: try spawnJumpField(number, in: &engine)
        default: assertionFailure("\(kind) has no handler")
        }
    }

    /// Makes something that others set off.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: The kind.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func spawnTargetEntity(
        _ number: EntityNumber, _ kind: SpawnClass, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch kind {
        case .targetTempEntity: self[number].use = .temporaryEntity
        case .targetSpeaker: spawnSpeaker(number, in: &engine)
        case .targetExplosion:
            self[number].use = .explosion
            engine[number].flags = .hidden
        case .targetChangelevel: spawnExit(number, in: &engine)
        case .targetSecret: spawnCounted(number, isSecret: true, in: &engine)
        case .targetGoal: spawnCounted(number, isSecret: false, in: &engine)
        case .targetSplash:
            self[number].use = .splash
            self[number].moveDirection = engine[number].state.angles.moveDirection
            engine[number].state.angles = .zero
            if self[number].count == 0 { self[number].count = 32 }
            engine[number].flags = .hidden
        case .targetSpawner: spawnSpawner(number, in: &engine)
        case .targetBlaster: spawnBlaster(number, in: &engine)
        case .targetCrosslevelTrigger:
            self[number].use = .crossLevelTrigger
            engine[number].flags = .hidden
        case .targetCrosslevelTarget:
            if self[number].delay == 0 { self[number].delay = 1 }
            engine[number].flags = .hidden
            self[number].think = .crossLevelCheck
            self[number].nextThink = level.time + self[number].delay
        case .targetLaser:
            // Everything else has to be there before it fires.
            self[number].think = .laserStart
            self[number].nextThink = level.time + 1
        case .targetHelp: spawnHelp(number, in: &engine)
        case .targetActor: spawnActorCorner(number, in: &engine)
        case .targetLightramp: spawnLightRamp(number, in: &engine)
        case .targetEarthquake: spawnEarthquake(number, in: &engine)
        case .targetCharacter: try spawnCharacter(number, in: &engine)
        case .targetString:
            if self[number].keys.message == nil { self[number].keys.message = "" }
            self[number].use = .display
        default: assertionFailure("\(kind) has no handler")
        }
    }

    /// Makes anything else.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: The kind.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func spawnOtherEntity(
        _ number: EntityNumber, _ kind: SpawnClass, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch kind {
        case .worldspawn: try spawnWorld(number, in: &engine)
        case .itemHealth: spawnHealth(number, .medium, in: &engine)
        case .itemHealthSmall: spawnHealth(number, .small, in: &engine)
        case .itemHealthLarge: spawnHealth(number, .large, in: &engine)
        case .itemHealthMega: spawnHealth(number, .mega, in: &engine)
        case .infoPlayerStart: spawnStart(number, in: engine)
        case .infoPlayerDeathmatch: spawnDeathmatchStart(number, in: &engine)
        case .infoPlayerCoop: spawnCooperativeStart(number, in: &engine)
        case .infoNull: free(number, in: &engine)
        case .infoNotnull:
            let origin = engine[number].state.origin
            engine[number].absoluteBox = BoundingBox(from: origin, to: origin)
        case .light: spawnLight(number, in: &engine)
        case .pathCorner: spawnPathCorner(number, in: &engine)
        case .pointCombat: spawnCombatPoint(number, in: &engine)
        case .turretBreach: try spawnTurret(number, in: &engine)
        case .turretBase: try spawnTurretBase(number, in: &engine)
        case .miscViper: spawnShip(number, "models/ships/viper/tris.md2", in: &engine)
        case .miscStroggShip: spawnShip(number, "models/ships/strogg1/tris.md2", in: &engine)
        case .miscViperBomb: spawnBomb(number, in: &engine)
        case .miscTeleporter: try spawnTeleporter(number, in: &engine)
        case .miscTeleporterDest: spawnTeleporterExit(number, in: &engine)
        default: spawnModel(number, kind, in: &engine)
        }
    }

    /// Makes a model that stands or lies in the level.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: The kind.
    ///   - engine: What the game can ask of the server.
    private mutating func spawnModel(
        _ number: EntityNumber, _ kind: SpawnClass, in engine: inout some GameEngine
    ) {
        switch kind {
        case .viewthing: spawnViewThing(number, in: &engine)
        case .lightMine1: place(number, .mineLight, in: &engine)
        case .lightMine2: place(number, .secondMineLight, in: &engine)
        case .miscExplobox: spawnBarrel(number, in: &engine)
        case .miscBanner: place(number, .banner, .banner, in: &engine)
        case .miscSatelliteDish:
            self[number].use = .satelliteDish
            place(number, .satelliteDish, in: &engine)
        case .miscGibArm: spawnBodyPart(number, "arm", in: &engine)
        case .miscGibLeg: spawnBodyPart(number, "leg", in: &engine)
        case .miscGibHead: spawnBodyPart(number, "head", in: &engine)
        case .miscDeadsoldier: spawnDeadSoldier(number, in: &engine)
        case .miscBigviper: place(number, .bigViper, in: &engine)
        case .miscBlackhole: place(number, .blackHole, .blackHole, in: &engine)
        case .miscEastertank: place(number, .easterTank, .easterTank, in: &engine)
        case .miscEasterchick: place(number, .easterChick, .easterChick, in: &engine)
        case .miscEasterchick2: place(number, .easterChick, .secondEasterChick, in: &engine)
        case .monsterCommanderBody: spawnCommanderBody(number, in: &engine)
        case .infoPlayerIntermission: break  // SP_info_player_intermission is empty.
        default: assertionFailure("\(kind) has no handler")
        }
    }
}
