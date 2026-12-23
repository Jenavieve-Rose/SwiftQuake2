// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Game
import Quake2Networking
import Testing

@Suite("What the game and the server share")
struct SharedEntityTests {
    @Test("The numbers are those of game.h")
    func numbers() {
        #expect([Solidity.none, .trigger, .box, .brushModel].map(\.rawValue) == [0, 1, 2, 3])
        #expect([ServerFlags.hidden, .deadMonster, .monster].map(\.rawValue) == [1, 2, 4])
    }

    @Test("An empty place has nothing in it and touches nothing")
    func emptyPlace() throws {
        let number = try #require(EntityNumber(1023))
        let entity = SharedEntity(number: number)
        #expect(entity.state == EntityState(number: number))
        #expect(!entity.isInUse && entity.solidity == .none && entity.linkCount == 0)
        #expect(entity.clusterCount == 0 && entity.owner == nil)
    }

    @Test("References to two uses of one place differ")
    func references() {
        let old = EntityReference(number: .world, generation: 1)
        #expect(old != EntityReference(number: .world, generation: 2))
    }
}
