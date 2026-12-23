// SPDX-License-Identifier: GPL-2.0-or-later
import Quake2Collision
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport
import Testing

@Suite("Messages")
struct MessageTests {
    /// Writes a message and reads it again.
    ///
    /// - Parameter message: The message.
    /// - Returns: Its bytes, and what became of it.
    /// - Throws: `MalformedDataError` if it can't be read.
    private static func sent(_ message: ServerMessage) throws -> (bytes: [UInt8], received: [ServerMessage]) {
        var writer = MessageWriter()
        writer.write(message, version: .current)
        var decoder = ServerMessageDecoder(accepting: .live)
        return (writer.bytes, try decoder.decode(writer.bytes))
    }

    @Test("Messages that no retail demo holds come through")
    func rare() throws {
        let place = SIMD3<Float>(8, -16, 0.125)
        for message: ServerMessage in [
            .nothing, .disconnect, .reconnect, .print(.chat, "hello\n"), .commands("changing\n"),
            .inventory((0..<256).map { Int16($0) - 100 }), .centerPrint("caf\u{E9} \u{FF}"),
            .download(DownloadPiece(bytes: [1, 2, 3], percent: 40)), .download(.missing),
            .sound(SoundMessage(sound: SoundIndex(rawValue: 4), position: place)),
        ] {
            #expect(try Self.sent(message).received == [message])
        }
    }

    @Test("A shot with a silencer has the bit for it beside its weapon")
    func flashes() throws {
        let entity = try #require(EntityNumber(258))
        let quiet = PlayerFlashMessage(entity: entity, weapon: .railgun, isSilenced: true)
        let loud = PlayerFlashMessage(entity: entity, weapon: .railgun)
        #expect(try Self.sent(.playerFlash(quiet)).bytes == [1, 2, 1, 128 | PlayerFlash.railgun.rawValue])
        #expect(try Self.sent(.playerFlash(quiet)).received == [.playerFlash(quiet)])
        #expect(try Self.sent(.playerFlash(loud)).received == [.playerFlash(loud)])
        let monster = MonsterFlashMessage(entity: entity, number: try #require(MonsterFlash(rawValue: 210)))
        #expect(try Self.sent(.monsterFlash(monster)).bytes == [2, 2, 1, 210])
        #expect(try Self.sent(.monsterFlash(monster)).received == [.monsterFlash(monster)])
    }

    @Test("A frame made from its parts comes through")
    func frame() throws {
        let state = EntityState(number: try #require(EntityNumber(300)))
        let player = PlayerDelta(from: PlayerState(), to: PlayerState())
        let change = EntityChange.changed(try #require(EntityDelta(from: state, to: state, isForced: true)))
        let frame = FrameMessage(number: 5, base: 4, suppressedCount: 1, areas: [3], player: player, entities: [change])
        #expect(try Self.sent(.frame(frame)).received == [.frame(frame)])
    }

    @Test("A sound's delay keeps its milliseconds", arguments: [UInt8(1), 251, 253, 255])
    func soundDelay(milliseconds: UInt8) throws {
        let entity = try #require(EntityNumber(1023))
        let sound = SoundMessage(
            sound: SoundIndex(rawValue: 4), volume: 0.5, attenuation: 2, delay: milliseconds,
            source: SoundMessage.Source(entity: entity, channel: 7))
        let result = try Self.sent(.sound(sound))
        #expect(result.bytes == [9, 27, 4, 127, 128, milliseconds, 0xFF, 0x1F])
    }

    @Test("Steam that lasts says how long; one puff doesn't")
    func steam() throws {
        var steam = TemporaryEntity(.steam)
        steam.identifier = -1
        steam.duration = 500
        steam.direction = ByteDirections.vectors[5]
        #expect(try Self.sent(.temporaryEntity(steam)).bytes.count == 15)
        steam.identifier = 3
        let lasting = try Self.sent(.temporaryEntity(steam))
        #expect(lasting.bytes.count == 19)
        #expect(lasting.received == [.temporaryEntity(steam)])
    }

    @Test("Each kind of temporary entity but the two that id's client doesn't know comes through")
    func temporaryEntities() throws {
        #expect(TemporaryEntity.Kind.allCases.count == 56)
        for kind in TemporaryEntity.Kind.allCases {
            var effect = TemporaryEntity(kind)
            for value in kind.layout where value == .position { effect.position = SIMD3(1, 2, 3) }
            guard !kind.layout.isEmpty else {
                #expect(kind == .blueRailTrail || kind == .flame)
                #expect(throws: MalformedDataError.self) { try Self.sent(.temporaryEntity(effect)) }
                continue
            }
            if kind.layout.contains(.direction) { effect.direction = ByteDirections.vectors[5] }
            #expect(try Self.sent(.temporaryEntity(effect)).received == [.temporaryEntity(effect)])
        }
    }

    @Test("The 210 monster flashes belong to one weapon each")
    func monsterFlashes() {
        let numbers = MonsterWeapon.allCases.flatMap { $0.flashes.map(\.rawValue) }
        #expect(numbers.sorted() == Array(1...210))
        #expect(MonsterFlash(rawValue: 210)?.weapon == .widow2BeamSweep)
        #expect(MonsterFlash(rawValue: 0)?.weapon == nil)
        #expect(MonsterFlash(rawValue: 211) == nil)
    }

    @Test("The texts have their places")
    func configStrings() {
        #expect(ConfigStringIndex.model(ModelIndex(rawValue: 1)).rawValue == 33)
        #expect(ConfigStringIndex.sound(SoundIndex(rawValue: 1)).rawValue == 289)
        #expect(ConfigStringIndex.image(1).rawValue == 545)
        #expect(ConfigStringIndex.lightStyle(1).rawValue == 801)
        #expect(ConfigStringIndex.item(1).rawValue == 1057)
        #expect(ConfigStringIndex.playerSkin(0)?.rawValue == 1312)
        #expect(ConfigStringIndex.playerSkin(256) == nil)
        #expect(ConfigStringIndex.general(511)?.rawValue == 2079)
        #expect(ConfigStringIndex.general(512) == nil)
        #expect(ConfigStringIndex.general(-1) == nil)
        #expect(ConfigStringIndex(rawValue: 2080) == nil)
    }

    @Test("Only a demo may be of another protocol", arguments: [Int32(25), 26, 32, 34, 35])
    func versions(number: Int32) throws {
        let data = ServerData(
            version: ProtocolVersion(rawValue: number), serverCount: 7, isRecorded: false, gameFolder: "xatrix",
            playerIndex: nil, mapName: "victory.pcx")
        var message = MessageWriter()
        message.write(.serverData(data), version: .current)
        var live = ServerMessageDecoder(accepting: .live)
        #expect((try? live.decode(message.bytes)) == (number == 34 ? [.serverData(data)] : nil))
        var recorded = ServerMessageDecoder(accepting: .recorded)
        #expect((try? recorded.decode(message.bytes)) == ((26...34).contains(number) ? [.serverData(data)] : nil))
    }

    @Test("What a client sends comes through, and its commands only with the packet's number")
    func clientMessages() throws {
        var command = UserCommand()
        command.forward = 400
        command.milliseconds = 16
        let move = MoveMessage(lastFrame: 77, commands: [UserCommand(), command, command])
        var message = MessageWriter()
        message.write(.nothing, sequence: 9)
        message.write(.userInfo("\\name\\Mo"), sequence: 9)
        message.write(.move(move), sequence: 9)
        message.write(.command("say hi"), sequence: 9)
        let received = try ClientMessage.decode(message.bytes, sequence: 9)
        #expect(received == [.nothing, .userInfo("\\name\\Mo"), .move(move), .command("say hi")])
        guard case .move(let other) = try ClientMessage.decode(message.bytes, sequence: 10)[2] else {
            Issue.record("no move")
            return
        }
        #expect(!other.isGenuine)
        #expect(other.commands == move.commands)
    }

    @Test(
        "A client's message that isn't one is refused", arguments: [[0], [5], [2, 1, 2], [3, 65], [4]] as [[UInt8]])
    func badClientMessages(bytes: [UInt8]) {
        #expect(throws: MalformedDataError.self) { try ClientMessage.decode(bytes, sequence: 0) }
    }
}
