// SPDX-License-Identifier: GPL-2.0-or-later
// The functions of target_character, target_string and func_clock in id's game/g_misc.c.
import Foundation
import Quake2Foundation
import Quake2Networking

extension GameWorld {
    /// The meaning of a clock's ``GameEntity/spawnFlags``.
    private enum ClockSpawnFlags {
        /// It counts up.
        static let countsUp: Int32 = 1

        /// It counts down.
        static let countsDown: Int32 = 2

        /// It waits until it is set off.
        static let startsOff: Int32 = 4

        /// It can be set off again.
        static let repeats: Int32 = 8
    }

    // MARK: Displays

    /// Makes one character of a display (`SP_target_character`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the map doesn't say its model.
    mutating func spawnCharacter(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        self[number].movement = .push
        try setModel(of: number, in: &engine)
        engine[number].solidity = .brushModel
        engine[number].state.frame = 12
        engine.link(number)
    }

    /// Shows a display's text on the characters of its team (`target_string_use`).
    ///
    /// - Parameters:
    ///   - number: The display.
    ///   - engine: What the game can ask of the server.
    func showText(of number: EntityNumber, in engine: inout some GameEngine) {
        let text = Array((self[number].keys.message ?? "").unicodeScalars)
        var next = engine.entity(self[number].teamLeader)
        while let character = next {
            let position = Int(self[character].count) - 1
            if position != -1 {
                engine[character].state.frame =
                    switch text.indices.contains(position) ? text[position] : " " {
                    case let digit where "0"..."9" ~= digit: UInt16(digit.value - 48)
                    case "-": 10
                    case ":": 11
                    default: 12
                    }
            }
            next = engine.entity(self[character].nextInTeam)
        }
    }

    // MARK: Clocks

    /// Makes a clock, which counts or shows the time of day (`SP_func_clock`).
    ///
    /// - Parameters:
    ///   - number: The entity.
    ///   - engine: What the game can ask of the server.
    mutating func spawnClock(_ number: EntityNumber, in engine: inout some GameEngine) {
        let flags = self[number].spawnFlags
        let lacksCount = flags & ClockSpawnFlags.countsDown != 0 && self[number].count == 0
        guard self[number].keys.target != nil, !lacksCount else {
            let missing = self[number].keys.target == nil ? "target" : "count"
            let place = engine[number].state.origin.consoleText
            engine.log("\(self[number].className ?? "") with no \(missing) at \(place)\n")
            free(number, in: &engine)
            return
        }
        if flags & ClockSpawnFlags.countsUp != 0, self[number].count == 0 { self[number].count = 3600 }
        resetClock(number)
        self[number].keys.message = ""
        self[number].think = .clockCount
        if flags & ClockSpawnFlags.startsOff != 0 {
            self[number].use = .clock
        } else {
            self[number].nextThink = level.time + 1
        }
    }

    /// Sets a clock back to its beginning (`func_clock_reset`).
    ///
    /// - Parameter number: The clock.
    private mutating func resetClock(_ number: EntityNumber) {
        self[number].activator = nil
        if self[number].spawnFlags & ClockSpawnFlags.countsUp != 0 {
            self[number].health = 0
            self[number].wait = Float(self[number].count)
        } else if self[number].spawnFlags & ClockSpawnFlags.countsDown != 0 {
            self[number].health = self[number].count
            self[number].wait = 0
        }
    }

    /// Returns what a clock shows (`func_clock_format_countdown`).
    ///
    /// - Parameters:
    ///   - seconds: The seconds that it counts.
    ///   - style: 0 for seconds, 1 for minutes too, 2 for hours too.
    /// - Returns: The text, or `nil` for any other style.
    static func clockText(for seconds: Int32, style: Int32) -> String? {
        switch style {
        case 0: clockText([seconds])
        case 1: clockText([seconds / 60, seconds % 60])
        case 2: clockText([seconds / 3600, seconds % 3600 / 60, seconds % 60])
        default: nil
        }
    }

    /// Returns numbers as a clock shows them: with two places each, of which only the first may begin with a space.
    ///
    /// - Parameter numbers: The numbers.
    /// - Returns: The text, of at most 15 characters.
    private static func clockText(_ numbers: [Int32]) -> String {
        var text = Array(
            numbers.map { String(repeating: " ", count: max(0, 2 - "\($0)".count)) + "\($0)" }
                .joined(separator: ":").prefix(15))
        for position in [3, 6] where position < text.count && text[position] == " " { text[position] = "0" }
        return String(text)
    }

    /// Shows the next time, and sets off the path target when a clock has come to its end (`func_clock_think`).
    ///
    /// - Parameters:
    ///   - number: The clock.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func advanceClock(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        if engine.entity(self[number].enemy) == nil, let target = self[number].keys.target {
            let found = entity(named: target, after: nil, in: engine)
            self[number].enemy = found.map { engine.reference(to: $0) }
        }
        guard let display = engine.entity(self[number].enemy) else { return }
        let flags = self[number].spawnFlags
        let countsUp = flags & ClockSpawnFlags.countsUp != 0
        let countsDown = !countsUp && flags & ClockSpawnFlags.countsDown != 0
        let seconds = self[number].health
        if countsUp || countsDown {
            if let text = Self.clockText(for: seconds, style: self[number].style) { self[number].keys.message = text }
            self[number].health += countsUp ? 1 : -1
        } else {
            let time = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
            let numbers = [time.hour, time.minute, time.second].map { Int32($0 ?? 0) }
            self[number].keys.message = Self.clockText(numbers)
        }
        self[display].keys.message = self[number].keys.message
        try use(display, by: number, activator: number, in: &engine)
        let count = Float(self[number].health)
        let isOver =
            countsUp && count > self[number].wait
            || flags & ClockSpawnFlags.countsDown != 0 && count < self[number].wait
        if isOver {
            try endClock(number, in: &engine)
            guard flags & ClockSpawnFlags.repeats != 0 else { return }
            resetClock(number)
            if flags & ClockSpawnFlags.startsOff != 0 { return }
        }
        self[number].nextThink = level.time + 1
    }

    /// Sets off what a clock's path target names, without the text that the clock shows.
    ///
    /// - Parameters:
    ///   - number: The clock.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    private mutating func endClock(_ number: EntityNumber, in engine: inout some GameEngine) throws(EngineError) {
        let clock = engine.reference(to: number)
        let message = self[number].keys.message
        self[number].keys.message = nil
        try usePathTarget(of: number, activator: engine.entity(self[number].activator), in: &engine)
        if isPresent(clock, in: engine) { self[number].keys.message = message }
    }

    /// Starts a clock (`func_clock_use`).
    ///
    /// - Parameters:
    ///   - number: The clock.
    ///   - activator: Whoever sets it off.
    ///   - engine: What the game can ask of the server.
    /// - Throws: `EngineError` if the level can't go on.
    mutating func useClock(
        _ number: EntityNumber, activator: EntityNumber?, in engine: inout some GameEngine
    ) throws(EngineError) {
        if self[number].spawnFlags & ClockSpawnFlags.repeats == 0 { self[number].use = nil }
        guard engine.entity(self[number].activator) == nil else { return }
        self[number].activator = activator.map { engine.reference(to: $0) }
        try advanceClock(number, in: &engine)
    }
}
