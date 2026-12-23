// SPDX-License-Identifier: GPL-2.0-or-later
// ED_NewString, ED_ParseField and ED_ParseEdict of id's game/g_spawn.c, and the part of fields in g_save.c that maps use.
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// Reads what a map says about one entity (`ED_ParseEdict`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - text: The map's text, behind the opening brace.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError.drop` if the text ends too early.
    mutating func parseEntity(
        _ number: EntityNumber, from text: inout TextParser, in engine: inout some GameEngine
    ) throws(EngineError) {
        spawnKeys = SpawnKeys()
        var isEmpty = true
        while true {
            guard let key = text.next() else { throw .drop("ED_ParseEntity: EOF without closing brace") }
            if key.hasPrefix("}") { break }
            guard let value = text.next() else { throw .drop("ED_ParseEntity: EOF without closing brace") }
            if value.hasPrefix("}") { throw .drop("ED_ParseEntity: closing brace without data") }
            isEmpty = false
            // Such keys are notes for the tools that make maps.
            if key.hasPrefix("_") { continue }
            let name = key.lowercased()
            let isKnown =
                setText(name, to: value, of: number) || setNumber(name, to: value, of: number)
                || setPlace(name, to: value, of: number, in: &engine) || setSpawnKey(name, to: value)
            if !isKnown { engine.log("\(key) is not a field\n") }
        }
        if isEmpty { clear(number, in: &engine) }
    }

    // MARK: Fields

    /// Sets a text of an entity.
    ///
    /// - Parameters:
    ///   - key: The name of the field, in small letters.
    ///   - value: The text.
    ///   - number: The entity.
    /// - Returns: `false` if there is no such text.
    private mutating func setText(_ key: String, to value: String, of number: EntityNumber) -> Bool {
        let text = Self.unescaped(value)
        switch key {
        case "classname": self[number].className = text
        case "model": self[number].keys.model = text
        case "target": self[number].keys.target = text
        case "targetname": self[number].keys.name = text
        case "pathtarget": self[number].keys.pathTarget = text
        case "deathtarget": self[number].keys.deathTarget = text
        case "killtarget": self[number].keys.killTarget = text
        case "combattarget": self[number].keys.combatTarget = text
        case "message": self[number].keys.message = text
        case "team": self[number].keys.team = text
        case "map": self[number].keys.map = text
        default: return false
        }
        return true
    }

    /// Sets a number of an entity.
    ///
    /// - Parameters:
    ///   - key: The name of the field, in small letters.
    ///   - value: The number as text.
    ///   - number: The entity.
    /// - Returns: `false` if there is no such number.
    private mutating func setNumber(_ key: String, to value: String, of number: EntityNumber) -> Bool {
        let whole = Int32(cText: value)
        let fraction = Float(Double(cText: value))
        switch key {
        case "spawnflags": self[number].spawnFlags = whole
        case "style": self[number].style = whole
        case "count": self[number].count = whole
        case "health": self[number].health = whole
        case "sounds": self[number].soundSet = whole
        case "dmg": self[number].damage = whole
        case "mass": self[number].mass = whole
        case "speed": self[number].speed = fraction
        case "accel": self[number].acceleration = fraction
        case "decel": self[number].deceleration = fraction
        case "wait": self[number].wait = fraction
        case "delay": self[number].delay = fraction
        case "random": self[number].randomWait = fraction
        case "volume": self[number].volume = fraction
        case "attenuation": self[number].attenuation = fraction
        case "light": break  // Only the light program uses it.
        default: return false
        }
        return true
    }

    /// Sets a place or a direction of an entity.
    ///
    /// - Parameters:
    ///   - key: The name of the field, in small letters.
    ///   - value: The numbers as text.
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Returns: `false` if there is no such place.
    private mutating func setPlace(
        _ key: String, to value: String, of number: EntityNumber, in engine: inout some GameEngine
    ) -> Bool {
        switch key {
        case "origin": engine[number].state.origin = Self.vector(value)
        case "angles": engine[number].state.angles = Self.vector(value)
        case "angle": engine[number].state.angles = SIMD3(0, Float(Double(cText: value)), 0)
        case "move_origin": self[number].muzzleOffset = Self.vector(value)
        case "move_angles": self[number].aimAngles = Self.vector(value)
        default: return false
        }
        return true
    }

    /// Sets what only matters while the entity is made.
    ///
    /// - Parameters:
    ///   - key: The name of the field, in small letters.
    ///   - value: The value as text.
    /// - Returns: `false` if there is no such field.
    private mutating func setSpawnKey(_ key: String, to value: String) -> Bool {
        let text = Self.unescaped(value)
        let whole = Int32(cText: value)
        let fraction = Float(Double(cText: value))
        switch key {
        case "lip": spawnKeys.lip = whole
        case "distance": spawnKeys.distance = whole
        case "height": spawnKeys.height = whole
        case "noise": spawnKeys.noise = text
        case "pausetime": spawnKeys.pauseTime = fraction
        case "item": spawnKeys.item = text
        case "gravity": spawnKeys.gravity = text
        case "sky": spawnKeys.sky = text
        case "skyrotate": spawnKeys.skyRotation = fraction
        case "skyaxis": spawnKeys.skyAxis = Self.vector(value)
        case "minyaw": spawnKeys.minimumYaw = fraction
        case "maxyaw": spawnKeys.maximumYaw = fraction
        case "minpitch": spawnKeys.minimumPitch = fraction
        case "maxpitch": spawnKeys.maximumPitch = fraction
        case "nextmap": spawnKeys.nextMap = text
        default: return false
        }
        return true
    }

    // MARK: Values

    /// Returns a text with its line ends (`ED_NewString`).
    ///
    /// - Parameter text: The text, in which `\n` stands for a line end and any other pair for a backslash.
    /// - Returns: The text as players see it.
    static func unescaped(_ text: String) -> String {
        guard text.contains("\\") else { return text }
        var result = ""
        var characters = text.unicodeScalars.makeIterator()
        while let character = characters.next() {
            if character == "\\" {
                result += characters.next() == "n" ? "\n" : "\\"
            } else {
                result.unicodeScalars.append(character)
            }
        }
        return result
    }

    /// Returns the three numbers of a text.
    ///
    /// Those that it lacks are 0.
    ///
    /// - Parameter text: The text.
    /// - Returns: The numbers.
    private static func vector(_ text: String) -> SIMD3<Float> {
        var result = SIMD3<Float>.zero
        let words = text.split { $0 == " " || $0.isWhitespace }
        for (axis, word) in words.prefix(3).enumerated() { result[axis] = Float(Double(cText: String(word))) }
        return result
    }
}
