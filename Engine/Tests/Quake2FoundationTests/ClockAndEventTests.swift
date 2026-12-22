// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Testing

@Suite("Clock, events and errors")
struct ClockAndEventTests {
    @Test(
        "A frame's length follows timescale and fixedtime as in Qcommon_Frame",
        arguments: [
            (16, 1, 0, 16), (16, 0.5, 0, 8), (1, 0.1, 0, 1), (0, 1, 0, 1), (16, 0, 0, 16), (0, 0, 0, 0),
            (16, 2.9, 0, 46), (16, 2, 100, 100), (16, 2, 0.5, 0), (16, -1, 0, 1), (16, .infinity, 0, 1),
        ] as [(Int32, Float, Float, Int32)])
    func frameLength(milliseconds: Int32, timeScale: Float, fixedTime: Float, expected: Int32) {
        #expect(HostClock(timeScale: timeScale, fixedTime: fixedTime).frameLength(after: milliseconds) == expected)
    }

    @Test("Events come out in the order they went in")
    func queue() {
        var queue = EventQueue()
        #expect(queue.next() == nil)
        queue.append(.key(.escape, isDown: true, time: 5))
        queue.append(.consoleLine("status"))
        #expect(queue.next() == .key(.escape, isDown: true, time: 5))
        queue.append(.quit)
        #expect(queue.next() == .consoleLine("status"))
        #expect(queue.next() == .quit)
        #expect(queue.next() == nil)
    }

    @Test("An error says what id's Com_Error prints and tells the players")
    func errors() {
        let error = EngineError.drop("bad map")
        #expect(error.consoleText == "********************\nERROR: bad map\n********************\n")
        #expect(error.serverFarewell == "Server crashed: bad map\n")
        #expect(EngineError.fatal("x").serverFarewell == "Server fatal crashed: x\n")
        #expect(EngineError.disconnect("bye").serverFarewell == nil)
    }

    @Test("Keys keep id's numbers and names")
    func keys() {
        #expect(KeyCode.mouse1.rawValue == 200)
        #expect(KeyCode(name: "mwheelup")?.rawValue == 240)
        #expect(KeyCode(name: "a") == KeyCode(rawValue: 97))
        #expect(KeyCode(name: "nothing") == nil)
        #expect(KeyCode(name: "") == nil)
        #expect(KeyCode.space.name == "SPACE")
        #expect(KeyCode(rawValue: 59).name == ";")
        #expect(KeyCode(rawValue: 153).name == "<UNKNOWN KEYNUM>")
        #expect(KeyCode(name: "\u{E9}")?.rawValue == 0xE9)
    }

    @Test(
        "Numbers are written as C's %f writes them",
        arguments: [
            (0.1, "0.100000"), (3.5, "3.500000"), (-0.25, "-0.250000"), (1e10, "10000000000.000000"),
            (0.0000005, "0.000000"), (0.0000015, "0.000002"), (.leastNonzeroMagnitude, "0.000000"),
            (0.9999999, "1.000000"),
            (.greatestFiniteMagnitude, "340282346638528859811704183484516925440.000000"), (.infinity, "inf"),
        ] as [(Float, String)])
    func fixedPoint(value: Float, text: String) {
        #expect(value.fixedPointText == text)
    }

    @Test(
        "Text turns into a number as C's atof reads it",
        arguments: [
            ("12abc", 12), ("  -7.25e1xyz", -72.5), (".5", 0.5), ("5.", 5), ("+3", 3), ("-", 0), ("", 0), ("1e", 1),
            ("1e+", 1), ("1e-3", 0.001), ("abc", 0), ("0x10", 0), ("inf", 0), ("nan", 0),
            (".", 0), ("1e400", .infinity),
        ] as [(String, Double)])
    func number(text: String, value: Double) {
        #expect(Double(cText: text) == value)
    }
}
