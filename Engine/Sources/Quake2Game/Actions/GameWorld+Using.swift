// SPDX-License-Identifier: GPL-2.0-or-later
// Calls the functions that id's game stores in the field use.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Sets off an entity, if it can be set off.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - other: What sets it off.
    ///   - activator: Whoever began it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func use(
        _ number: EntityNumber, by other: EntityNumber?, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let action = self[number].use else { return }
        switch action {
        case .platform: try usePlatform(number, in: &engine)
        case .rotating: switchRotating(number, in: &engine)
        case .button: try pressButton(number, by: activator, in: &engine)
        case .door: try useDoor(number, activator: activator, in: &engine)
        case .train: try useTrain(number, activator: activator, in: &engine)
        case .elevator: try useElevator(number, by: other, in: &engine)
        case .timer: try useTimer(number, activator: activator, in: &engine)
        case .conveyor: switchConveyor(number)
        case .secretDoor: try openSecretDoor(number, in: &engine)
        case .killBox: try clearSpace(for: number, in: &engine)
        case .trigger: try fireTrigger(number, activator: activator, in: &engine)
        case .triggerEnable: enableTrigger(number, in: &engine)
        case .relay: try useTargets(of: number, activator: activator, in: &engine)
        case .key: try useKeyTrigger(number, activator: activator, in: &engine)
        case .counter: try useCounter(number, activator: activator, in: &engine)
        case .hurt: switchHurtField(number, in: &engine)
        case .monster: try callMonster(number, activator: activator, in: &engine)
        case .monsterAppear: callHiddenMonster(number, activator: activator, in: engine)
        case .actor: try startActor(number, in: &engine)
        case .bossStand: removeBoss(number, in: &engine)
        case .added(let action):
            let rules = rules
            try rules.use(number, by: other, activator: activator, action, world: &self, engine: &engine)
        case .temporaryEntity, .speaker, .help, .secret, .goal, .explosion, .changeLevel, .splash, .spawner, .blaster,
            .crossLevelTrigger, .laser, .lightRamp, .earthquake:
            try useTarget(number, action, by: other, activator: activator, in: &engine)
        case .item, .areaPortal, .light, .wall, .object, .explosive, .explosiveSpawn, .blackHole, .commanderBody,
            .ship, .bomb, .satelliteDish, .display, .clock:
            try useScenery(number, action, by: other, activator: activator, in: &engine)
        }
    }

    /// Sets off one of the entities whose names begin with `target_`.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - action: What happens.
    ///   - other: What sets it off.
    ///   - activator: Whoever began it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func useTarget(
        _ number: EntityNumber, _ action: UseAction, by other: EntityNumber?, activator: EntityNumber?,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        switch action {
        case .temporaryEntity: showEffect(of: number, in: &engine)
        case .speaker: useSpeaker(number, in: &engine)
        case .help: useHelp(number)
        case .secret: try useCounted(number, isSecret: true, activator: activator, in: &engine)
        case .goal: try useCounted(number, isSecret: false, activator: activator, in: &engine)
        case .explosion: try useExplosion(number, activator: activator, in: &engine)
        case .changeLevel: try useExit(number, by: other, activator: activator, in: &engine)
        case .splash: try useSplash(number, activator: activator, in: &engine)
        case .spawner: try useSpawner(number, in: &engine)
        case .blaster: try useBlaster(number, in: &engine)
        case .crossLevelTrigger:
            session.crossLevelFlags |= self[number].spawnFlags
            free(number, in: &engine)
        case .laser: try useLaser(number, activator: activator, in: &engine)
        case .lightRamp: useLightRamp(number, in: &engine)
        case .earthquake: useEarthquake(number, activator: activator, in: &engine)
        default: assertionFailure("\(action) has no handler")
        }
    }

    /// Sets off a thing that stands in the level.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - action: What happens.
    ///   - other: What sets it off.
    ///   - activator: Whoever began it.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func useScenery(
        _ number: EntityNumber, _ action: UseAction, by other: EntityNumber?, activator: EntityNumber?,
        in engine: inout some GameEngine
    ) throws(EngineError) {
        switch action {
        case .item: showItem(number, in: &engine)
        case .areaPortal:
            self[number].count ^= 1
            engine.setAreaPortal(Int(self[number].style), isOpen: self[number].count != 0)
        case .light: useLight(number, in: &engine)
        case .wall: try useWall(number, in: &engine)
        case .object: try useObject(number, in: &engine)
        case .explosive: try breakExplosive(number, by: number, attacker: other, in: &engine)
        case .explosiveSpawn: try showExplosive(number, in: &engine)
        case .blackHole: free(number, in: &engine)
        case .commanderBody: useCommanderBody(number, in: &engine)
        case .ship: try useShip(number, activator: activator, in: &engine)
        case .bomb: dropBomb(number, activator: activator, in: &engine)
        case .satelliteDish: useSatelliteDish(number, in: &engine)
        case .display: showText(of: number, in: &engine)
        case .clock: try useClock(number, activator: activator, in: &engine)
        default: assertionFailure("\(action) has no handler")
        }
    }
}
