// SPDX-License-Identifier: GPL-2.0-or-later
// Use_Boss3, Think_Boss3Stand and SP_monster_boss3_stand of id's game/m_boss3.c, and BossExplode of m_supertank.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The pictures of the Makron who stands out of reach (`FRAME_stand201` to `FRAME_stand260`).
    private static let bossStance: ClosedRange<UInt16> = 414...473

    /// Makes the Makron who only stands there until something sets him off (`SP_monster_boss3_stand`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnStandingBoss(_ number: EntityNumber, in engine: inout some GameEngine) {
        self[number].movement = .step
        engine[number].solidity = .box
        self[number].keys.model = "models/monsters/boss3/rider/tris.md2"
        engine[number].state.model = engine.modelIndex(named: "models/monsters/boss3/rider/tris.md2")
        engine[number].state.frame = Self.bossStance.lowerBound
        _ = engine.soundIndex(named: "misc/bigtele.wav")
        engine[number].box = BoundingBox(from: SIMD3(-32, -32, 0), to: SIMD3(32, 32, 90))
        self[number].use = .bossStand
        planNextFrame(.bossStand, for: number)
        engine.link(number)
    }

    /// Shows the next picture of the standing Makron (`Think_Boss3Stand`).
    ///
    /// - Parameters:
    ///   - number: The Makron.
    ///   - engine: What the game can ask of the server.
    mutating func showNextStance(of number: EntityNumber, in engine: inout some GameEngine) {
        let frame = engine[number].state.frame
        engine[number].state.frame = frame == Self.bossStance.upperBound ? Self.bossStance.lowerBound : frame &+ 1
        self[number].nextThink = level.time(after: LevelState.frameTime)
    }

    /// Lets the standing Makron go away with a flash (`Use_Boss3`).
    ///
    /// - Parameters:
    ///   - number: The Makron.
    ///   - engine: What the game can ask of the server.
    mutating func removeBoss(_ number: EntityNumber, in engine: inout some GameEngine) {
        let origin = engine[number].state.origin
        var effect = TemporaryEntity(.bossTeleport)
        effect.position = origin
        engine.send(.temporaryEntity(effect), to: .withinSight(of: origin), isReliable: false)
        free(number, in: &engine)
    }

    /// Where a big monster explodes, one after the other, as shares of 24 units from its middle.
    private static let explosionPlaces: [SIMD2<Float>] = [
        SIMD2(-1, -1), SIMD2(1, 1), SIMD2(1, -1), SIMD2(-1, 1), SIMD2(-2, -2), SIMD2(2, 2), SIMD2(-2, 2), SIMD2(2, -2),
    ]

    /// What is left of a big monster.
    private static let bossPieces = MonsterPieces(
        [
            MonsterPieces.Piece("sm_meat", count: 4), MonsterPieces.Piece("sm_metal", .metallic, count: 8),
            MonsterPieces.Piece("chest"),
        ], head: MonsterPieces.Piece("gear", .metallic))

    /// Lets a big monster explode in eight places, and then fall to pieces (`BossExplode`).
    ///
    /// - Parameters:
    ///   - number: The monster.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func explodeBoss(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].think = .bossExplode
        let origin = engine[number].state.origin
        var place = origin
        place.z += Float(24 + (random.next() & 15))
        let step = Int(self[number].count)
        self[number].count &+= 1
        if step == Self.explosionPlaces.count {
            engine[number].state.sound = .none
            try tearApart(number, into: Self.bossPieces, damage: 500, attenuation: nil, in: &engine)
            return
        }
        if Self.explosionPlaces.indices.contains(step) {
            place.x += 24 * Self.explosionPlaces[step].x
            place.y += 24 * Self.explosionPlaces[step].y
        }
        var effect = TemporaryEntity(.explosion1)
        effect.position = place
        engine.send(.temporaryEntity(effect), to: .withinSight(of: origin), isReliable: false)
        self[number].nextThink = level.time(after: 0.1)
    }

    // MARK: Spawning

    /// Makes an entity the monster that its class name says.
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - kind: Which monster it becomes.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func spawnMonster(
        _ number: EntityNumber, _ kind: SpawnClass, in engine: inout some GameEngine
    ) throws(EngineError) {
        switch kind {
        case .miscActor: StageActor.spawn(number, world: &self, engine: &engine)
        case .miscInsane: Prisoner.spawn(number, world: &self, engine: &engine)
        case .turretDriver: TurretDriver.spawn(number, world: &self, engine: &engine)
        case .monsterBerserk: Berserk.spawn(number, world: &self, engine: &engine)
        case .monsterGladiator: Gladiator.spawn(number, world: &self, engine: &engine)
        case .monsterGunner: Gunner.spawn(number, world: &self, engine: &engine)
        case .monsterInfantry: Infantry.spawn(number, world: &self, engine: &engine)
        case .monsterSoldierLight: Soldier.spawn(number, as: .light, world: &self, engine: &engine)
        case .monsterSoldier: Soldier.spawn(number, as: .shotgun, world: &self, engine: &engine)
        case .monsterSoldierSs: Soldier.spawn(number, as: .machineGun, world: &self, engine: &engine)
        case .monsterTank: Tank.spawn(number, isCommander: false, world: &self, engine: &engine)
        case .monsterTankCommander: Tank.spawn(number, isCommander: true, world: &self, engine: &engine)
        case .monsterMedic: Medic.spawn(number, world: &self, engine: &engine)
        case .monsterFlipper: Shark.spawn(number, world: &self, engine: &engine)
        case .monsterChick: IronMaiden.spawn(number, world: &self, engine: &engine)
        case .monsterParasite: Parasite.spawn(number, world: &self, engine: &engine)
        case .monsterFlyer: Flyer.spawn(number, world: &self, engine: &engine)
        case .monsterBrain: Brain.spawn(number, world: &self, engine: &engine)
        case .monsterFloater: Technician.spawn(number, world: &self, engine: &engine)
        case .monsterHover: Icarus.spawn(number, world: &self, engine: &engine)
        case .monsterMutant: Mutant.spawn(number, world: &self, engine: &engine)
        case .monsterSupertank: Supertank.spawn(number, world: &self, engine: &engine)
        case .monsterBoss2: Hornet.spawn(number, world: &self, engine: &engine)
        case .monsterBoss3Stand: spawnStandingBoss(number, in: &engine)
        case .monsterJorg: Jorg.spawn(number, world: &self, engine: &engine)
        default: assertionFailure("\(kind) has no handler")
        }
    }
}
