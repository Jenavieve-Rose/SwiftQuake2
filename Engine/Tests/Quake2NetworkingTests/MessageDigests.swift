// SPDX-License-Identifier: GPL-2.0-or-later
// The values that the reference's traced_reads.h puts into a digest, in the order in which id's client reads them.
import Quake2Foundation
import Quake2Networking
import Quake2TestSupport

extension CaptureDigest {
    /// Adds a text as its length and its bytes.
    ///
    /// - Parameter text: The text.
    private mutating func add(_ text: String) {
        add(text.latin1Bytes.count)
        add(text.latin1Bytes)
    }

    /// Adds a message.
    ///
    /// What is inside a frame is added by ``add(_:)-(FrameSnapshot)`` instead.
    ///
    /// - Parameter message: The message.
    mutating func add(_ message: ServerMessage) {
        add(Int(message.kind.rawValue))
        switch message {
        case .nothing, .disconnect, .reconnect, .frame, .baseline, .download: break
        case .layout(let text), .commands(let text), .centerPrint(let text): add(text)
        case .print(let level, let text):
            add(Int(level.rawValue))
            add(text)
        case .configString(let index, let text):
            add(index.rawValue)
            add(text)
        case .inventory(let counts): for count in counts { add(Int(count)) }
        case .playerFlash(let flash):
            add(flash.entity.index)
            add(Int(flash.weapon.rawValue) | (flash.isSilenced ? 128 : 0))
        case .monsterFlash(let flash):
            add(flash.entity.index)
            add(Int(flash.number.rawValue))
        case .sound(let sound): add(sound)
        case .serverData(let data): add(data)
        case .temporaryEntity(let effect): add(effect)
        }
    }

    /// Adds what the first message of a map says (`CL_ParseServerData`).
    ///
    /// - Parameter data: What it says.
    private mutating func add(_ data: ServerData) {
        add(Int(data.version.rawValue))
        add(Int(data.serverCount))
        add(data.isRecorded)
        add(data.gameFolder)
        add(data.playerIndex ?? -1)
        add(data.mapName)
    }

    /// Adds a sound (`CL_ParseStartSoundPacket`).
    ///
    /// - Parameter sound: The sound.
    private mutating func add(_ sound: SoundMessage) {
        var flags = 0
        if sound.volume != nil { flags |= 1 }
        if sound.attenuation != nil { flags |= 2 }
        if sound.position != nil { flags |= 4 }
        if sound.source != nil { flags |= 8 }
        if sound.delay != nil { flags |= 16 }
        add(flags)
        add(Int(sound.sound.rawValue))
        if let volume = sound.volume { add(Int(volume * 255)) }
        if let attenuation = sound.attenuation { add(Int(attenuation * 64)) }
        if let delay = sound.delay { add(Int(delay)) }
        if let source = sound.source { add(source.entity.index << 3 | Int(source.channel)) }
        if let position = sound.position { add(position) }
    }

    /// Adds a temporary entity (`CL_ParseTEnt`).
    ///
    /// - Parameter effect: The temporary entity.
    private mutating func add(_ effect: TemporaryEntity) {
        add(Int(effect.kind.rawValue))
        for value in effect.kind.layout {
            switch value {
            case .count: add(Int(effect.count))
            case .position: add(effect.position)
            case .end: add(effect.end)
            case .offset: add(effect.offset)
            case .direction: add(effect.direction)
            case .color: add(Int(effect.color))
            case .entity: add(effect.entity.index)
            case .otherEntity: add(effect.otherEntity.index)
            case .magnitude: add(Int(effect.magnitude))
            case .identifier: add(Int(effect.identifier))
            case .duration: if effect.lasts { add(Int(effect.duration)) }
            }
        }
    }

    /// Adds a frame as the client has it at last (`add_frame`).
    ///
    /// - Parameter frame: The frame.
    mutating func add(_ frame: FrameSnapshot) {
        add(Int(frame.number))
        add(Int(frame.base))
        add(frame.isValid)
        add(Int(frame.suppressedCount))
        add(frame.areas + [UInt8](repeating: 0, count: MessageLimits.areaByteCount - frame.areas.count))
        add(frame.player)
        add(frame.entities.count)
        for entity in frame.entities { add(entity) }
    }
}
