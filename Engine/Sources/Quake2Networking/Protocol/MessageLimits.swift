// SPDX-License-Identifier: GPL-2.0-or-later
// The limits of id's qcommon/qcommon.h and game/q_shared.h that a message has to keep.

/// The sizes that id's protocol fixes.
///
/// Each number read from a message is compared with one of them, or with the range of its type, before anything
/// uses it.
public enum MessageLimits {
    /// The largest packet in bytes, with its header (`MAX_MSGLEN`).
    public static let packetSize = 1400

    /// How much may wait to be sent reliably, in bytes: a packet without its header (`MAX_MSGLEN - 16`).
    public static let reliableSize = 1384

    /// How many entities there can be, the world among them (`MAX_EDICTS`).
    public static let entityCount = 1024

    /// How many players there can be (`MAX_CLIENTS`).
    public static let playerCount = 256

    /// How many kinds of things a player can carry (`MAX_ITEMS`).
    public static let itemCount = 256

    /// How many bytes say which areas of a map can be seen (`MAX_MAP_AREAS / 8`).
    public static let areaByteCount = 32
}
