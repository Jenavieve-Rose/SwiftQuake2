// SPDX-License-Identifier: GPL-2.0-or-later
// Calls the functions that id's game stores in the fields think, prethink and endfunc.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Does what an entity has planned.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - action: What it does.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func think(
        _ number: EntityNumber, _ action: ThinkAction, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch action {
        case .free: free(number, in: &engine)
        case .fireDelayedTargets:
            let entity = engine.reference(to: number)
            try useTargets(of: number, activator: engine.entity(self[number].activator), in: &engine)
            if isPresent(entity, in: engine) { free(number, in: &engine) }
        case .settleOnFloor: settleOnFloor(number, in: &engine)
        case .added(let action):
            let rules = rules
            try rules.think(number, action, world: &self, engine: &engine)
        case .moveBegin, .moveFinal, .moveDone, .moveAccelerating, .turnBegin, .turnFinal, .turnDone, .platformGoDown,
            .buttonReturn, .doorGoDown, .doorMatchSpeeds, .doorSpawnTrigger, .trainFind, .trainNext, .elevatorFind,
            .timerFire, .secretDoorSlide, .secretDoorReturn, .secretDoorClose, .turretStart, .turretAim:
            try thinkAsMover(number, action, in: &engine)
        case .monster, .monsterStart, .monsterAppear, .fliesArrive, .fliesLeave, .driverStart, .driver, .bossExplode,
            .icarusFall, .makronTorso, .makronAppear, .bossStand:
            try thinkAsMonster(number, action, in: &engine)
        case .triggerReady: self[number].nextThink = 0
        case .explosionExplode: try fireExplosion(number, in: &engine)
        case .crossLevelCheck: try checkCrossLevel(number, in: &engine)
        case .laserStart: try startLaser(number, in: &engine)
        case .laserFire: try fireLaser(number, in: &engine)
        case .lightRamp: changeLight(number, in: &engine)
        case .earthquake: shake(number, in: &engine)
        case .itemDropToFloor: dropToFloor(number, in: &engine)
        case .itemRespawn: respawnItem(number, in: &engine)
        case .itemMakeTouchable: makeTouchable(number, in: engine)
        case .grenadeExplode: try explodeGrenade(number, in: &engine)
        case .bfgBurn: try burnWithBFG(number, in: &engine)
        case .bfgFlash: try flashBFG(number, in: &engine)
        case .megaHealth: wearOffHealth(number, in: &engine)
        case .gibSettle, .viewThing, .objectRelease, .barrelExplode, .animate, .commanderBodyFall, .commanderBodyDrop,
            .satelliteDishTurn, .clockCount, .bombTilt, .nameStart, .addStarts:
            try thinkAsScenery(number, action, in: &engine)
        }
    }

    /// Lets a monster, or what is left of one, do what it does next.
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - action: What it does.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func thinkAsMonster(
        _ number: EntityNumber, _ action: ThinkAction, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch action {
        case .monster: try thinkAsMonster(number, in: &engine)
        case .monsterStart(let motion): try startMonster(number, motion, in: &engine)
        case .monsterAppear: try showHiddenMonster(number, in: &engine)
        case .fliesArrive: bringFlies(to: number, in: &engine)
        case .fliesLeave: sendFliesAway(from: number, in: &engine)
        case .driverStart: seatDriver(number, in: &engine)
        case .driver: try aim(asDriver: number, in: &engine)
        case .bossExplode: try explodeBoss(number, in: &engine)
        case .icarusFall: Icarus.fall(number, world: &self, engine: &engine)
        case .makronTorso: Makron.twitchTorso(number, world: &self, engine: &engine)
        case .makronAppear: try Makron.appear(number, world: &self, engine: &engine)
        case .bossStand: showNextStance(of: number, in: &engine)
        default: assertionFailure("\(action) has no handler")
        }
    }

    /// Does what a mover or a turret has planned.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - action: What it does.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func thinkAsMover(
        _ number: EntityNumber, _ action: ThinkAction, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch action {
        case .moveBegin: try beginMove(of: number, in: &engine)
        case .moveFinal: try finishMove(of: number, in: &engine)
        case .moveDone: try endMove(of: number, in: &engine)
        case .moveAccelerating: try accelerateMove(of: number, in: &engine)
        case .turnBegin: try beginTurn(of: number, in: &engine)
        case .turnFinal: try finishTurn(of: number, in: &engine)
        case .turnDone: try endTurn(of: number, in: &engine)
        case .platformGoDown: try lowerPlatform(number, in: &engine)
        case .buttonReturn: try returnButton(number, in: &engine)
        case .doorGoDown: try closeDoor(number, in: &engine)
        case .doorMatchSpeeds: matchDoorSpeeds(of: number, in: engine)
        case .doorSpawnTrigger: try spawnDoorTrigger(for: number, in: &engine)
        case .trainFind: placeTrain(number, in: &engine)
        case .trainNext: try sendTrainOn(number, in: &engine)
        case .elevatorFind: prepareElevator(number, in: &engine)
        case .timerFire: try fireTimer(number, in: &engine)
        case .secretDoorSlide:
            try startMove(of: number, to: self[number].secondPosition, then: .secretDoorOpen, in: &engine)
        case .secretDoorReturn:
            try startMove(of: number, to: self[number].firstPosition, then: .secretDoorHalfway, in: &engine)
        case .secretDoorClose: try startMove(of: number, to: .zero, then: .secretDoorClosed, in: &engine)
        case .turretStart: try startTurret(number, in: &engine)
        case .turretAim: try aimTurret(number, in: &engine)
        default: assertionFailure("\(action) has no handler")
        }
    }

    /// Does what a thing that stands or lies in the level has planned.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - action: What it does.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func thinkAsScenery(
        _ number: EntityNumber, _ action: ThinkAction, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch action {
        case .gibSettle: settleGib(number, in: &engine)
        case .viewThing:
            engine[number].state.frame = (engine[number].state.frame &+ 1) % 7
            self[number].nextThink = level.time(after: LevelState.frameTime)
        case .objectRelease: releaseObject(number)
        case .barrelExplode: try explodeBarrel(number, in: &engine)
        case .animate(let loop): animate(number, loop, in: &engine)
        case .commanderBodyFall: fallOver(number, in: &engine)
        case .commanderBodyDrop:
            self[number].movement = .toss
            engine[number].state.origin.z += 2
        case .satelliteDishTurn: turnSatelliteDish(number, in: &engine)
        case .clockCount: try advanceClock(number, in: &engine)
        case .bombTilt: tiltBomb(number, in: &engine)
        case .nameStart: nameStart(number, in: engine)
        case .addStarts: try addStarts(in: &engine)
        default: assertionFailure("\(action) has no handler")
        }
    }

    /// Does what follows when a mover has come to its end.
    ///
    /// - Parameters:
    ///   - number: The mover.
    ///   - ending: What follows.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func endMove(
        of number: EntityNumber, _ ending: MoveEnding, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch ending {
        case .platformAtTop: stopPlatform(number, at: .top, in: &engine)
        case .platformAtBottom: stopPlatform(number, at: .bottom, in: &engine)
        case .buttonPressed: try fireButton(number, in: &engine)
        case .buttonReleased: releaseButton(number, in: &engine)
        case .doorAtTop: stopDoor(number, at: .top, in: &engine)
        case .doorAtBottom: stopDoor(number, at: .bottom, in: &engine)
        case .trainAtCorner: try stopTrain(number, in: &engine)
        case .secretDoorAside, .secretDoorOpen, .secretDoorHalfway, .secretDoorClosed:
            continueSecretDoor(number, after: ending, in: &engine)
        case .added(let action):
            let rules = rules
            try rules.endMove(of: number, action, world: &self, engine: &engine)
        }
    }
}
