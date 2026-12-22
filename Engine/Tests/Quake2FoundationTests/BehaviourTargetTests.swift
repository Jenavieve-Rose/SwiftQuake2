// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Foundation
import Testing

@Suite("Behaviour target")
struct BehaviourTargetTests {
    @Test("The version and protocol are those of id's qcommon.h")
    func summary() {
        #expect(BehaviourTarget.version == "3.19")
        #expect(BehaviourTarget.networkProtocol == 34)
        #expect(BehaviourTarget.summary == "Quake II 3.19, protocol 34")
    }
}
