// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Commands
import Quake2Foundation
import Testing

@Suite("Console variables")
struct ConsoleVariablesTests {
    /// Returns an interpreter with variables of each kind.
    ///
    /// - Returns: The interpreter.
    private func makeInterpreter() -> CommandInterpreter<Void> {
        var interpreter = CommandInterpreter<Void>()
        interpreter.variables.register("basedir", default: ".", flags: .writeProtected)
        interpreter.variables.register("cheats", default: "0", flags: [.serverInfo, .latch])
        interpreter.variables.register("name", default: "Bitterman", flags: [.userInfo, .archive])
        interpreter.variables.register("plain", default: "1", flags: [])
        interpreter.variables.isUserInfoModified = false
        return interpreter
    }

    @Test("B-1.9: set with u or s respects write protection and latching")
    func protection() {
        var interpreter = makeInterpreter()
        interpreter.variables.isServerRunning = true
        _ = interpreter.execute("set basedir /elsewhere u")
        #expect(interpreter.takeOutput() == "basedir is write protected.\n")
        #expect(interpreter.variables["basedir"]?.text == ".")
        #expect(interpreter.variables["basedir"]?.flags == .writeProtected)

        _ = interpreter.execute("set cheats 1 s")
        #expect(interpreter.takeOutput() == "cheats will be changed for next game.\n")
        #expect(interpreter.variables["cheats"]?.text == "0")
        #expect(interpreter.variables["cheats"]?.latchedText == "1")
    }

    @Test("B-1.10: replacing a variable drops a value that waits")
    func replaceClearsLatch() {
        var interpreter = makeInterpreter()
        interpreter.variables.isServerRunning = true
        interpreter.variables.set("cheats", to: "2")
        interpreter.variables.replace("cheats", with: "1", flags: [.serverInfo, .latch])
        interpreter.variables.applyLatchedValues()
        #expect(interpreter.variables["cheats"]?.text == "1")
    }

    @Test("B-1.4: a waiting value is gone once the variable is set with no server running")
    func latchWithoutServer() {
        var interpreter = makeInterpreter()
        interpreter.variables.isServerRunning = true
        interpreter.variables.set("cheats", to: "2")
        interpreter.variables.isServerRunning = false
        interpreter.variables.set("cheats", to: "3")
        #expect(interpreter.variables["cheats"]?.latchedText == nil)
        interpreter.variables.applyLatchedValues()
        #expect(interpreter.variables["cheats"]?.text == "3")
    }

    @Test("B-1.15: a variable that joins the userinfo is sent at once", arguments: ["set plain 2 u", "set fresh 1 u"])
    func joiningUserInfo(command: String) {
        var interpreter = makeInterpreter()
        _ = interpreter.execute(command)
        #expect(interpreter.variables.isUserInfoModified)
    }

    @Test("Typed references read a variable as a number, a switch or a text")
    func references() {
        var variables = ConsoleVariables()
        let scale = VariableReference<Float>("timescale", default: "1.5")
        let limit = VariableReference<Int32>("maxclients", default: "4.9", flags: .serverInfo)
        let cheats = VariableReference<Bool>("cheats", default: "1")
        let skin = VariableReference<String>("skin", default: "male/grunt")
        #expect(variables[scale] == 1.5)
        variables.register(scale)
        variables.register(limit)
        variables.register(cheats)
        variables.set("timescale", to: "2")
        variables.set("cheats", to: "0")
        #expect(variables[scale] == 2)
        #expect(variables[limit] == 4)
        #expect(variables[cheats] == false)
        #expect(variables[skin] == "male/grunt")
        #expect(variables["maxclients"]?.flags == .serverInfo)
    }

    @Test("The configuration file gets the archived variables, the newest first")
    func archive() {
        var interpreter = makeInterpreter()
        interpreter.variables.register("hand", default: "2", flags: .archive)
        #expect(interpreter.variables.configurationText == "set hand \"2\"\nset name \"Bitterman\"\n")
    }

    @Test("A change is reported once")
    func modification() {
        var interpreter = makeInterpreter()
        let changes = ["plain", "plain", "missing"].map { interpreter.variables.takeModification(of: $0) }
        #expect(changes == [true, false, false])
    }
}
