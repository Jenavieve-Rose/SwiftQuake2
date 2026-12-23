// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of target_lightramp and target_earthquake in id's game/g_target.c.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    // MARK: Lights that change slowly

    /// Makes an entity that changes how bright lights are (`SP_target_lightramp`).
    ///
    /// - Parameters:
    ///   - number: The entity, whose message has two letters: how bright the light is at first and at the end.
    ///   - engine: What the game can ask of the server.
    mutating func spawnLightRamp(_ number: EntityNumber, in engine: inout some GameEngine) {
        let place = engine[number].state.origin.consoleText
        let message = self[number].keys.message ?? ""
        let letters = Array(message.unicodeScalars)
        guard letters.count == 2, letters.allSatisfy({ "a"..."z" ~= $0 }), letters[0] != letters[1] else {
            engine.log("target_lightramp has bad ramp (\(message)) at \(place)\n")
            free(number, in: &engine)
            return
        }
        guard !engine.isDeathmatch else {
            free(number, in: &engine)
            return
        }
        guard self[number].keys.target != nil else {
            engine.log("\(self[number].className ?? "") with no target at \(place)\n")
            free(number, in: &engine)
            return
        }
        engine[number].flags.insert(.hidden)
        self[number].use = .lightRamp
        self[number].think = .lightRamp
        let first = Float(letters[0].value) - 97
        let last = Float(letters[1].value) - 97
        let frames = Double(self[number].speed) / LevelState.frameTime
        self[number].moveDirection = SIMD3(first, last, Float(Double(last - first) / frames))
    }

    /// Changes how bright the lights are, until the end (`target_lightramp_think`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func changeLight(_ number: EntityNumber, in engine: inout some GameEngine) {
        guard let light = engine.entity(self[number].enemy) else { return }
        let ramp = self[number].moveDirection
        let time = level.time - self[number].timestamp
        let steps = Double(time) / LevelState.frameTime * Double(ramp.z)
        let letter = UInt8(truncatingIfNeeded: Int32(truncatingLikeX86: Double(97 + ramp.x) + steps))
        let text = letter == 0 ? "" : String(UnicodeScalar(letter))
        engine.setConfigString(.lightStyle(UInt8(truncatingIfNeeded: self[light].style)), to: text)
        if time < self[number].speed {
            self[number].nextThink = level.time(after: LevelState.frameTime)
        } else if self[number].spawnFlags & 1 != 0 {
            self[number].moveDirection = SIMD3(ramp.y, ramp.x, ramp.z * -1)
        }
    }

    /// Begins to change the lights that an entity targets (`target_lightramp_use`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func useLightRamp(_ number: EntityNumber, in engine: inout some GameEngine) {
        if engine.entity(self[number].enemy) == nil {
            let name = self[number].className ?? ""
            let place = engine[number].state.origin.consoleText
            let target = self[number].keys.target ?? ""
            var next: EntityNumber?
            while let found = entity(named: target, after: next, in: engine) {
                next = found
                if self[found].className == "light" {
                    self[number].enemy = engine.reference(to: found)
                } else {
                    let other = "\(self[found].className ?? "") at \(engine[found].state.origin.consoleText)"
                    engine.log("\(name) at \(place) ")
                    engine.log("target \(target) (\(other)) is not a light\n")
                }
            }
            guard engine.entity(self[number].enemy) != nil else {
                engine.log("\(name) target \(target) not found at \(place)\n")
                free(number, in: &engine)
                return
            }
        }
        self[number].timestamp = level.time
        changeLight(number, in: &engine)
    }

    // MARK: Earthquakes

    /// Makes an entity that lets the whole level quake (`SP_target_earthquake`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnEarthquake(_ number: EntityNumber, in engine: inout some GameEngine) {
        if self[number].keys.name == nil {
            let place = engine[number].state.origin.consoleText
            engine.log("untargeted \(self[number].className ?? "") at \(place)\n")
        }
        if self[number].count == 0 { self[number].count = 5 }
        if self[number].speed == 0 { self[number].speed = 200 }
        engine[number].flags.insert(.hidden)
        self[number].think = .earthquake
        self[number].use = .earthquake
        self[number].noise = engine.soundIndex(named: "world/quake.wav")
    }

    /// Begins an earthquake (`target_earthquake_use`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    mutating func useEarthquake(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) {
        self[number].timestamp = level.time + Float(self[number].count)
        self[number].nextThink = level.time(after: LevelState.frameTime)
        self[number].activator = activator.map { engine.reference(to: $0) }
        self[number].lastMoveTime = 0
    }

    /// Throws up all players who stand on the ground (`target_earthquake_think`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func shake(_ number: EntityNumber, in engine: inout some GameEngine) {
        if self[number].lastMoveTime < level.time {
            let origin = engine[number].state.origin
            engine.play(SoundRequest(self[number].noise, of: number, attenuation: 0, at: origin))
            self[number].lastMoveTime = level.time(after: 0.5)
        }
        for index in 1...session.maximumPlayers {
            guard let player = EntityNumber(index), engine[player].isInUse,
                engine.entity(self[player].ground) != nil
            else { continue }
            self[player].ground = nil
            let velocity = self[player].velocity
            self[player].velocity.x = Float(Double(velocity.x) + random.signedValue() * 150)
            self[player].velocity.y = Float(Double(velocity.y) + random.signedValue() * 150)
            self[player].velocity.z = Float(Double(self[number].speed) * (100 / Double(self[player].mass)))
        }
        if level.time < self[number].timestamp {
            self[number].nextThink = level.time(after: LevelState.frameTime)
        }
    }
}
