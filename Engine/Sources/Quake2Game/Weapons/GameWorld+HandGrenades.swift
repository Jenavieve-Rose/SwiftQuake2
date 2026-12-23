// SPDX-License-Identifier: GPL-2.0-or-later
// weapon_grenade_fire and Weapon_Grenade of id's game/p_weapon.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The pictures of a grenade in the hand.
    private enum GrenadeFrames {
        /// The first of throwing it.
        static let throwStart: UInt8 = 1

        /// The one in which the pin is pulled.
        static let pin: UInt8 = 5

        /// The one in which it is held while the trigger is down.
        static let hold: UInt8 = 11

        /// The one in which it leaves the hand.
        static let release: UInt8 = 12

        /// The one that waits until the next can be thrown.
        static let throwEnd: UInt8 = 15

        /// Those of waiting.
        static let idle: ClosedRange<UInt8> = 16...48

        /// Those of waiting that stay for a while.
        static let pauses: [UInt8] = [29, 34, 39, 48]
    }

    /// How many seconds a grenade burns (`GRENADE_TIMER`).
    private static let grenadeTimer = 3.0

    /// How fast a grenade flies that is thrown at once (`GRENADE_MINSPEED`).
    private static let slowestThrow = 400.0

    /// How fast a grenade flies that was held as long as possible (`GRENADE_MAXSPEED`).
    private static let fastestThrow = 800.0

    /// Throws a grenade, the faster the longer it was held (`weapon_grenade_fire`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - isHeld: Whether it goes off in the hand.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func throwGrenade(
        by player: EntityNumber, isHeld: Bool, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let time = self[player: player]?.weaponry.grenadeTime else { return }
        let axes = aim(of: player)
        let start = muzzle(of: player, at: SIMD3(8, 8, eyeHeight(of: player)), along: axes, in: engine)
        let timer = time - level.time
        let gain = (Self.fastestThrow - Self.slowestThrow) / Self.grenadeTimer
        let speed = Self.slowestThrow + (Self.grenadeTimer - Double(timer)) * gain
        let grenade = Grenade(
            damage: hasQuad(player) ? 500 : 125, radius: 165, speed: Int32(truncatingLikeX86: speed), timer: timer,
            origin: isHeld ? .heldTooLong : .hand)
        try fire(grenade, from: player, at: start, along: axes.forward, in: &engine)
        // A grenade that is already in the hand flies even if the player has given the last one away.
        if loadedAmmunition(of: player) > 0 { useAmmunition(1, of: player, in: engine) }
        let ready = level.time(after: 1)
        self[player: player]?.weaponry.grenadeTime = ready
        guard self[player].life == .alive, engine[player].state.model == Self.playerModel, self[player].health > 0
        else { return }
        if isDucking(player, in: engine) {
            let frames = PlayerFrames.duckedThrowing
            startAnimation(
                from: frames.lowerBound - 1, to: frames.upperBound, .attack, of: player, in: &engine)
        } else {
            let frames = PlayerFrames.throwing
            startAnimation(from: frames.upperBound, to: frames.lowerBound, .reverse, of: player, in: &engine)
        }
    }

    /// Moves a grenade in the hand on by one picture (`Weapon_Grenade`).
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func thinkWithGrenade(
        of player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let weaponry = self[player: player]?.weaponry else { return }
        switch weaponry.phase {
        case .ready where weaponry.nextWeapon != nil: try changeWeapon(of: player, in: &engine)
        case .activating:
            self[player: player]?.weaponry.phase = .ready
            engine[player: player]?.state.gunFrame = GrenadeFrames.idle.lowerBound
        case .ready: waitWithGrenade(by: player, in: &engine)
        case .firing: try goOnThrowing(by: player, in: &engine)
        case .dropping: break
        }
    }

    /// Begins to throw a grenade if the trigger is down, or shows the next picture of waiting.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    private mutating func waitWithGrenade(by player: EntityNumber, in engine: inout some GameEngine) {
        if takeTrigger(of: player) {
            guard let record = self[player: player], let ammunition = record.weaponry.ammunition,
                record.belongings[ammunition] != 0
            else {
                clickEmpty(by: player, in: &engine)
                return
            }
            engine[player: player]?.state.gunFrame = GrenadeFrames.throwStart
            self[player: player]?.weaponry.phase = .firing
            self[player: player]?.weaponry.grenadeTime = 0
            return
        }
        guard let frame = engine[player: player]?.state.gunFrame else { return }
        if GrenadeFrames.pauses.contains(frame), random.next() & 15 != 0 { return }
        let next = frame &+ 1
        engine[player: player]?.state.gunFrame =
            next > GrenadeFrames.idle.upperBound ? GrenadeFrames.idle.lowerBound : next
    }

    /// Shows the next picture of throwing a grenade, which burns while the trigger is held.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func goOnThrowing(
        by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) {
        guard let frame = engine[player: player]?.state.gunFrame else { return }
        if frame == GrenadeFrames.pin { engine.play("weapons/hgrena1b.wav", of: player, on: .weapon) }
        if frame == GrenadeFrames.hold {
            guard try holdGrenade(by: player, in: &engine) else { return }
        }
        if engine[player: player]?.state.gunFrame == GrenadeFrames.release {
            self[player: player]?.weaponry.sound = .none
            try throwGrenade(by: player, isHeld: false, in: &engine)
        }
        guard let current = engine[player: player]?.state.gunFrame,
            let time = self[player: player]?.weaponry.grenadeTime
        else { return }
        if current == GrenadeFrames.throwEnd, level.time < time { return }
        engine[player: player]?.state.gunFrame = current &+ 1
        if current &+ 1 == GrenadeFrames.idle.lowerBound {
            self[player: player]?.weaponry.grenadeTime = 0
            self[player: player]?.weaponry.phase = .ready
        }
    }

    /// Lets a player hold a burning grenade, which goes off in the hand after a while.
    ///
    /// - Parameters:
    ///   - player: The player.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `true` if the throw goes on.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func holdGrenade(
        by player: EntityNumber, in engine: inout some GameEngine
    ) throws(EngineError) -> Bool {
        if self[player: player]?.weaponry.grenadeTime == 0 {
            let end = Float(Double(level.time) + Self.grenadeTimer + 0.2)
            self[player: player]?.weaponry.grenadeTime = end
            self[player: player]?.weaponry.sound = engine.soundIndex(named: "weapons/hgrenc1b.wav")
        }
        if let weaponry = self[player: player]?.weaponry, !weaponry.grenadeBlewUp, level.time >= weaponry.grenadeTime {
            self[player: player]?.weaponry.sound = .none
            try throwGrenade(by: player, isHeld: true, in: &engine)
            self[player: player]?.weaponry.grenadeBlewUp = true
        }
        guard let record = self[player: player], !record.buttons.contains(.attack) else { return false }
        guard record.weaponry.grenadeBlewUp else { return true }
        guard level.time >= record.weaponry.grenadeTime else { return false }
        engine[player: player]?.state.gunFrame = GrenadeFrames.throwEnd
        self[player: player]?.weaponry.grenadeBlewUp = false
        return true
    }
}
