// SPDX-License-Identifier: GPL-2.0-or-later

extension MessageWriter {
    /// Writes a server's message with the byte that begins it.
    ///
    /// - Parameters:
    ///   - message: The message.
    ///   - version: The protocol, which is always today's but for a demo that is written again as it was.
    public mutating func write(_ message: ServerMessage, version: ProtocolVersion = .current) {
        write(message.kind.rawValue)
        switch message {
        case .nothing, .disconnect, .reconnect: break
        case .playerFlash(let flash): flash.write(to: &self)
        case .monsterFlash(let flash): flash.write(to: &self)
        case .temporaryEntity(let effect): effect.write(to: &self)
        case .layout(let text), .commands(let text), .centerPrint(let text): write(text)
        case .inventory(let counts): for count in counts { write(count) }
        case .sound(let sound): sound.write(to: &self)
        case .print(let level, let text):
            write(level.rawValue)
            write(text)
        case .serverData(let data): data.write(to: &self)
        case .configString(let index, let text):
            write(Int16(truncatingIfNeeded: index.rawValue))
            write(text)
        case .baseline(let delta): delta.write(to: &self)
        case .download(let piece): piece.write(to: &self)
        case .frame(let frame): frame.write(to: &self, version: version)
        }
    }

    /// Writes the number of an entity that is on its own, not in a frame.
    ///
    /// - Parameter entity: The number.
    mutating func write(_ entity: EntityNumber) {
        write(Int16(truncatingIfNeeded: entity.index))
    }
}
