// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Testing

@Suite("Launch arguments")
struct LaunchArgumentsTests {
    @Test("B-1.11: a minus sign inside a word doesn't end the command")
    func minusSign() throws {
        let launch = try LaunchArguments(["q2", "+connect", "my-server.com", "+fov", "-5", "+map", "a", "-x", "b"])
        #expect(launch.commands == "connect my-server.com\nfov -5\nmap a\n")
    }

    @Test("B-1.11: an argument with a space stays one word")
    func spaces() throws {
        let launch = try LaunchArguments(["q2", "+set", "name", "John Smith", "+say", "hello there", "you"])
        #expect(launch.settings == "set name \"John Smith\"\n")
        #expect(launch.commands == "say \"hello there\" you\n")
    }

    @Test("Settings aren't run again as commands")
    func settingsOnce() throws {
        let launch = try LaunchArguments(["q2", "+map", "base1", "+set", "skill", "2", "+god"])
        #expect(launch.settings == "set skill 2\n")
        #expect(launch.commands == "map base1\ngod\n")
    }

    @Test("id's limits: 50 arguments of fewer than 128 characters")
    func limits() throws {
        let long = String(repeating: "x", count: 128)
        #expect(try LaunchArguments(["q2", "+say", long, "a"]).commands == "say  a\n")
        #expect(throws: EngineError.fatal("argc > MAX_NUM_ARGVS")) {
            try LaunchArguments(Array(repeating: "a", count: 51))
        }
    }
}
