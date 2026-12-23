// SPDX-License-Identifier: GPL-2.0-or-later
// svc_ops_e of id's qcommon/qcommon.h.

extension ServerMessage {
    /// The byte that begins a message from the server (`svc_ops_e`).
    ///
    /// ```swift
    /// message.write(ServerMessage.Kind.layout.rawValue)
    /// ```
    public enum Kind: UInt8, Sendable, CaseIterable {
        /// Never sent (`svc_bad`).
        case bad = 0

        /// A player's weapon flashes (`svc_muzzleflash`).
        case playerFlash = 1

        /// A monster's weapon flashes (`svc_muzzleflash2`).
        case monsterFlash = 2

        /// Something short happens, such as an explosion (`svc_temp_entity`).
        case temporaryEntity = 3

        /// What the status bar's language draws over the view, such as the scores (`svc_layout`).
        case layout = 4

        /// How many of each thing the player carries (`svc_inventory`).
        case inventory = 5

        /// Nothing (`svc_nop`).
        case nothing = 6

        /// The server throws the client out (`svc_disconnect`).
        case disconnect = 7

        /// The client must connect again (`svc_reconnect`).
        case reconnect = 8

        /// A sound begins (`svc_sound`).
        case sound = 9

        /// Text for the console (`svc_print`).
        case print = 10

        /// Commands for the client to run (`svc_stufftext`).
        case commands = 11

        /// Which game and map the server plays; the first message of all (`svc_serverdata`).
        case serverData = 12

        /// One of the texts that everything else refers to by number (`svc_configstring`).
        case configString = 13

        /// What an entity is like when it comes into view (`svc_spawnbaseline`).
        case baseline = 14

        /// Text for the middle of the screen (`svc_centerprint`).
        case centerPrint = 15

        /// A piece of a file (`svc_download`).
        case download = 16

        /// The player's state. It comes only inside a frame (`svc_playerinfo`).
        case playerInfo = 17

        /// The entities. They come only inside a frame (`svc_packetentities`).
        case entities = 18

        /// Never sent (`svc_deltapacketentities`).
        case entityChanges = 19

        /// Everything that the client sees at one moment (`svc_frame`).
        case frame = 20
    }
}
