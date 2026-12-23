// SPDX-License-Identifier: GPL-2.0-or-later
// Draw_FindPic of id's ref_soft/r_draw.c, Mod_LoadTexinfo of ref_soft/r_model.c and S_LoadSound of client/snd_mem.c.

/// The rules by which the game's short names become the names of files.
///
/// ```swift
/// AssetName.picture("conchars")  // pics/conchars.pcx
/// AssetName.sound("misc/udeath.wav")  // sound/misc/udeath.wav
/// ```
public enum AssetName {
    /// Returns the file of a picture for the menus or the status bar.
    ///
    /// - Parameter name: The name without a folder or an extension. After a slash or a backslash it is the whole name of
    ///   the file, such as `/players/male/grunt_i.pcx`.
    /// - Returns: The file's name.
    public static func picture(_ name: String) -> String {
        name.hasPrefix("/") || name.hasPrefix("\\") ? String(name.dropFirst()) : "pics/\(name).pcx"
    }

    /// Returns the file of a texture.
    ///
    /// - Parameter name: The name in a map, such as `e1u1/floor1_1`.
    /// - Returns: The file's name.
    public static func texture(_ name: String) -> String {
        "textures/\(name).wal"
    }

    /// Returns the file of a sound.
    ///
    /// - Parameter name: The name with its extension. After a `#` it is the whole name of the file.
    /// - Returns: The file's name, or `nil` for a name with a `*`, which is another file for each player's model.
    public static func sound(_ name: String) -> String? {
        if name.hasPrefix("*") { return nil }
        return name.hasPrefix("#") ? String(name.dropFirst()) : "sound/\(name)"
    }
}
