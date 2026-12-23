// SPDX-License-Identifier: GPL-2.0-or-later
// single_statusbar and dm_statusbar of id's game/g_spawn.c.

/// The programs by which the players' machines draw the status bar.
///
/// ```swift
/// engine.setConfigString(.statusBar, to: StatusBarLayout.single)
/// ```
enum StatusBarLayout {
    /// For one player and for a co-operative game (`single_statusbar`).
    static let single = """
        yb\t-24 xv\t0 hnum xv\t50 pic 0 if 2 \txv\t100 \tanum \txv\t150 \tpic 2 endif if 4 \txv\t200 \trnum \
        \txv\t250 \tpic 4 endif if 6 \txv\t296 \tpic 6 endif yb\t-50 if 7 \txv\t0 \tpic 7 \txv\t26 \tyb\t-42 \
        \tstat_string 8 \tyb\t-50 endif if 9 \txv\t262 \tnum\t2\t10 \txv\t296 \tpic\t9 endif if 11 \txv\t148 \
        \tpic\t11 endif\u{20}
        """

    /// For a deathmatch, with the score (`dm_statusbar`).
    static let deathmatch = """
        yb\t-24 xv\t0 hnum xv\t50 pic 0 if 2 \txv\t100 \tanum \txv\t150 \tpic 2 endif if 4 \txv\t200 \trnum \
        \txv\t250 \tpic 4 endif if 6 \txv\t296 \tpic 6 endif yb\t-50 if 7 \txv\t0 \tpic 7 \txv\t26 \tyb\t-42 \
        \tstat_string 8 \tyb\t-50 endif if 9 \txv\t246 \tnum\t2\t10 \txv\t296 \tpic\t9 endif if 11 \txv\t148 \
        \tpic\t11 endif xr\t-50 yt 2 num 3 14 if 17 xv 0 yb -58 string2 "SPECTATOR MODE" endif if 16 xv 0 yb \
        -68 string "Chasing" xv 64 stat_string 16 endif\u{20}
        """
}
