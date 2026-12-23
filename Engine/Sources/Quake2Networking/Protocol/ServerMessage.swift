// SPDX-License-Identifier: GPL-2.0-or-later

/// One message from a server.
///
/// A packet holds any number of them, one after the other.
///
/// ``ServerMessageDecoder`` takes a packet apart, and `MessageWriter.write(_:version:)` puts one together.
///
/// ```swift
/// for message in try decoder.decode(packet) {
///     if case .print(_, let text) = message { console.append(text) }
/// }
/// ```
public enum ServerMessage: Sendable, Hashable {
    /// A player's weapon flashes.
    case playerFlash(PlayerFlashMessage)

    /// A monster's weapon flashes.
    case monsterFlash(MonsterFlashMessage)

    /// Something short happens, such as an explosion.
    case temporaryEntity(TemporaryEntity)

    /// What the status bar's language draws over the view.
    case layout(String)

    /// How many of each of the 256 things the player carries.
    case inventory([Int16])

    /// Nothing.
    case nothing

    /// The server throws the client out.
    case disconnect

    /// The client must connect again.
    case reconnect

    /// A sound begins.
    case sound(SoundMessage)

    /// Text for the console, with its importance.
    case print(PrintLevel, String)

    /// Commands for the client to run.
    case commands(String)

    /// Which game and map the server plays.
    case serverData(ServerData)

    /// One of the texts that everything else refers to by number.
    case configString(ConfigStringIndex, String)

    /// What an entity is like when it comes into view, described from an entity of nothing but zeros.
    case baseline(EntityDelta)

    /// Text for the middle of the screen.
    case centerPrint(String)

    /// A piece of a file.
    case download(DownloadPiece)

    /// Everything that the client sees at one moment.
    case frame(FrameMessage)

    /// The byte that begins the message.
    public var kind: Kind {
        switch self {
        case .playerFlash: .playerFlash
        case .monsterFlash: .monsterFlash
        case .temporaryEntity: .temporaryEntity
        case .layout: .layout
        case .inventory: .inventory
        case .nothing: .nothing
        case .disconnect: .disconnect
        case .reconnect: .reconnect
        case .sound: .sound
        case .print: .print
        case .commands: .commands
        case .serverData: .serverData
        case .configString: .configString
        case .baseline: .baseline
        case .centerPrint: .centerPrint
        case .download: .download
        case .frame: .frame
        }
    }
}

/// How important a text for the console is (`PRINT_`).
///
/// ```swift
/// message.write(.print(.high, "server quit\n"), version: .current)
/// ```
public struct PrintLevel: RawRepresentable, Sendable, Hashable {
    /// The importance as id's number.
    ///
    /// One without a name is shown like any other.
    public let rawValue: UInt8

    /// Creates an importance from id's number.
    ///
    /// - Parameter rawValue: The number.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    /// What was picked up (`PRINT_LOW`).
    public static let low = PrintLevel(rawValue: 0)

    /// Who died (`PRINT_MEDIUM`).
    public static let medium = PrintLevel(rawValue: 1)

    /// What nobody should miss (`PRINT_HIGH`).
    public static let high = PrintLevel(rawValue: 2)

    /// What another player says (`PRINT_CHAT`).
    public static let chat = PrintLevel(rawValue: 3)
}
