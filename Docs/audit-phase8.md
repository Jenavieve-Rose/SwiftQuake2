# Audit: Phase 8, native game II: player

23 December 2026, on an Apple Silicon Mac with macOS 27.3, Xcode 27.3 and Swift 6.4.3.

## Gate

| Check | Result |
| --- | --- |
| `Scripts/verify.sh` | Passed: Debug and Release from nothing, the phase's tests optimised under Metal's validation and again under the Thread Sanitizer, and the app's own. The seven played games have processes of their own under the Thread Sanitizer. A first run stopped at a warning, with no test failed: two test processes had made the same link in the build folder at once. The gate now leaves out that one line |
| `Scripts/parity.sh --phase 8` | Passed: seven captures, each the same in three runs (two normal, one under the sanitizers) |
| `Scripts/parity.sh`, phases 6 and 7 | Passed: 14 captures. They were run again because this phase changes the game library and the programs that these captures come from |

The phase has 33 tests. Monsters come with Phase 9, and are left out of both sides until then (D-24).

## Tests

| Id | Result |
| --- | --- |
| T8.1 | `PlayedGameTests`: a player alone on `base1` for 4,000 steps of 50 ms, who moves, uses, picks up, fires each weapon, dies and begins again; and three on `fact2` for 3,000 steps, who drown, burn and run out of ammunition. After every step everything that the game knows and the number of random calls are part of the sums, with every packet. Bit for bit |
| T8.2 | `PlayedGameTests`: two players face each other on `base1` for 3,500 steps with each of the eleven weapons in turn, with and without the quad damage. What misses hits the walls. Bit for bit |
| T8.3 | The view, its bobbing, kicks and colours are part of the state and the packets of all seven runs |
| T8.4 | `PlayedGameTests`: a deathmatch of four on `q2dm1` for 4,000 steps, with changing rules, limits on time and frags, and the scoreboard's text. Bit for bit |
| T8.5 | `PlayedGameTests`: three partners on `base1` for 4,000 steps, and three guests who go from `security` to `jail3`, some of them dead, for 1,200. Bit for bit |
| T8.6 | `PlayedGameTests`: eight players who talk for 2,000 steps, with flood control, passwords, banned addresses and an intermission. `PlayerCommandTests`: the limits one by one |

## Phase items

| Id | Result |
| --- | --- |
| A8.1 | `PlayerCommandTests`: 20,000 senseless commands and 2,000 senseless settings neither stop the game nor break it. Names are cut to 15 characters, a chat line to 150 and a text for one player to 1,023. Items are found by name in the list, never by a number that a player sends |
| A8.2 | B-8.1 to B-8.16 have the owner's decision, but for B-8.15, whose fix changes no result |

## Standard audit

| Id | Result |
| --- | --- |
| S1 | Swift 6 mode, Debug and Release built from nothing with no warning |
| S2 | `swift format lint --strict` reports nothing |
| S3 | No escape and no `unsafe` expression in the game |
| S4 | No C idioms: weapons, their phases, animations, panels and handedness are enums or option sets. What id kept in variables shared by all players belongs to each player, but for the counter of B-8.16 |
| S5 | Every declaration has its comment, private ones and test helpers included |
| S6 | 39 new source files with 6,100 lines, none over 300. The longest function has 43. Of the tests' files `ScriptedClient.swift` has 306 |
| S7 | A command that makes no sense gets id's message, and the game goes on |
| S8 | Hostile commands and settings, limits out of range, shots without an end, dead players at a change of level and broken addresses are tested. T7.1 and T7.3 with monsters still wait for Phase 9 (D-24) |
| S9 | `verify.sh` checks the licence lines. The captures hold counts and sums only |
| S10 | `check-imports.sh` passes. Comments cite id's files |
| S11 | The game's frame is serial, as designed. B-8.1 to B-8.16 are recorded in [id-bugs.md](id-bugs.md) with their decisions and tests |

## Found in this phase

Sixteen rows, B-8.1 to B-8.16, listed in [id-bugs.md](id-bugs.md). The scripted players ended or froze id's own server in two ways, B-8.1 and B-8.2.

The comparisons found these mistakes in the port:

- The server emptied all places before it asked the game for a new level, so a player's health, score and cheats would have been lost at every change of level. This was in the code of Phase 6, whose scripted game didn't show it. The first runs with partners passed too, because their players had the usual values. `PlayerLifeTests` now holds it.
- A direction of a shot wasn't given the length 1 again after each hit, which changes its last bits.
- A ball of the BFG10K went too far back from what it hit.
- A watcher whose chosen item runs out goes on to the next player in id's game (B-8.13).

One mistake was in the reference: `gamemap` loaded levels that an earlier run had left in the folder, so a capture depended on what had run before. Each run of `refplay` now writes in a folder of its own.

Nine of the bugs' tests were tried with the fixes taken out, and each failed.

The runs reach 1,064 of the 1,210 lines of `p_client.c`, 673 of 692 of `p_view.c`, 960 of 1,006 of `p_weapon.c`, 592 of 678 of `g_weapon.c`, 337 of 372 of `p_hud.c` and 650 of 698 of `g_cmds.c`. `ObituaryTests` adds the messages that no run brought. The players' trail (`p_trail.c`) is laid in the runs without a deathmatch, and `PlayerTrailTests` asks it for places as monsters will. The blow that only monsters strike (`fire_hit`) waits for them.

## The retail game

The retail game, version 3.20 for Windows from GOG, was checked in CrossOver (D-20), with `phase8.py`.

| What | What the retail game did |
| --- | --- |
| B-8.1 | Confirmed. The game ended at `give Combat Armor` with `dmflags 2048` |
| B-8.3 | With `flood_msgs 0` all lines come through, and with 40 a player was stopped at the third in one run, and not at all in another: it depends on the memory beside the ten times. The console refuses a line with a single quotation mark, so only another program can send one |
| B-8.6 | Confirmed. `addip 999.300.1.1` is listed as 231.44.1.1, and `12345678901.2` as 53.2.0.0 |
| B-8.7 | Confirmed. A jump is 42.25 units high in a `trigger_gravity` of 3, and outside it |
| B-8.8 | Confirmed. The dead player came back without a name |
| `needpass` (D-23) | 1 with a password for players, 2 with one for those who watch, 3 with both, 0 with none. The port does the same |

The others weren't tried: they need a second player or don't show on the console.

The changes of retail 3.20 (D-23) that belong to this phase are in: `needpass`, joining during an intermission, clean flags on joining, and a railgun's shot that goes through gibs.

## Differences from id's code that aren't bugs

- A mission pack adds weapons through `GameRules`.
- The places of the trail are references to entities, in a value that belongs to the level.
- The list of banned addresses goes to the host as a request, which writes it into the port's own folder.

## Left for later

- The monsters, who follow a player's trail, dodge and strike, and saves (Phase 9).
- The host writes the list of banned addresses, and the client draws the scoreboard (Phase 10).
