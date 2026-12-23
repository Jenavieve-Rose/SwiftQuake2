// SPDX-License-Identifier: GPL-2.0-or-later
// The names of SCR_PlayCinematic in id's client/cl_cin.c. The music tracks were on the CD itself.

/// The cinematics and the music, which are too large for the archives and lie loose beside them.
extension GameFileSystem {
    /// Returns a cinematic.
    ///
    /// - Parameter name: Its name as a map gives it, such as `idlog.cin`.
    /// - Returns: The file, or `nil` if there is none.
    public func cinematic(named name: String) -> GameFile? {
        file(named: "video/" + name)
    }

    /// The names of the cinematics of the current game and the base game.
    ///
    /// - Complexity: O(*n*), where *n* is the number of files in the archives and in the folders `video`.
    public var cinematicNames: [String] {
        names(matching: "video/*.cin").map { String($0.dropFirst("video/".count)) }.sorted()
    }

    /// Returns a music track.
    ///
    /// The player's copy of the CD holds each track as `music/02.ogg` and so on; that the names have two digits is
    /// Yamagi's rule, because id's code played the CD itself.
    ///
    /// - Parameter number: The track's number on the CD, as a map gives it. The first with music is 2.
    /// - Returns: The file, or `nil` if there is none.
    public func musicTrack(_ number: Int) -> GameFile? {
        guard (0...99).contains(number) else { return nil }
        return file(named: "music/\(number < 10 ? "0" : "")\(number).ogg")
    }

    /// The numbers of the music tracks that there are, for the current game or the base game.
    ///
    /// - Complexity: O(*n*), where *n* is the number of files in the archives and in the folders `music`.
    public var musicTracks: [Int] {
        names(matching: "music/[0-9][0-9].ogg").compactMap { Int($0.dropFirst("music/".count).prefix(2)) }.sorted()
    }
}
