# Audit: Phase 6, server and game boundary

23 December 2026, on an Apple Silicon Mac with macOS 27.3, Xcode 27.3 and Swift 6.4.3.

## Gate

| Check | Result |
| --- | --- |
| `Scripts/verify.sh` | Passed: Debug and Release from nothing, the phase's tests optimised under Metal's validation and again under the Thread Sanitizer, and the app's own |
| `Scripts/parity.sh --phase 6`, twice | Passed: six captures, each the same in three runs (two normal, one under the sanitizers) and the same both times |
| `Scripts/parity.sh`, every phase | Passed: all 34 captures. It was run in full because this phase patches id's server and gives the reference's stand-in for the network real addresses |

The phase has 50 tests.

The tests were tried on copies of the server with one deliberate mistake each. Of 16, 13 were caught. Three showed gaps: a player inside solid rock when `map_noareas` turns the areas off, a player whose router picks another port, and the number of players who can play together. Tests now catch these too.

## Tests

| Id | Result |
| --- | --- |
| T6.1 | `RetailWorldTests`, `WorldTests`: four rows of 500 steps each on `base1`, `strike` and `rhangar1`: links, box queries, traces and contents, bit for bit |
| T6.2 | `PlayTests`: the scripted game for 500 frames with one player on `base1`. Every byte that the server sent, and every entity after each step, are those of id's server |
| T6.3 | The same run holds the texts, the baselines and the whole sign-on of `base1`. `SignOnTests` cuts a text that is too long, and lets only the status bar run over several places |
| T6.4 | `PlayTests`: 32 players on `q2dm1` for 300 frames, with `com_parallel` 0 and 1, both equal to id's server |
| T6.5 | `PlayTests`: eight players on `fact1`, where a quarter of the packets get lost, and others come late or twice; some movements are too long for `sv_enforcetime`. `MovementCommandTests` counts what is let through |
| T6.6 | `PlayTests`: twelve players in a deathmatch and four in co-operative play who fall silent, leave, are kicked, are refused and join again, while the map changes twice. `ConnectionTests` has each case by itself, and a player whose port changes |

`HostileClientTests` sends 5,000 packets with impossible numbers, texts of any bytes and random messages. The server drops the sender and goes on.

## Phase items

| Id | Result |
| --- | --- |
| A6.1 | The server's files import `Quake2Assets`, `Quake2Collision`, `Quake2Commands`, `Quake2FileSystem`, `Quake2Foundation`, `Quake2Game`, `Quake2Networking` and Foundation, and the package lets them see no more. `GameServer` is generic over `GameModule`, and names no game's type |
| A6.2 | An entity's number is an `EntityNumber`, which can't be made from a number outside 0 to 1,023. A player's place is looked up with a range check, and a game that speaks to something else gets an error, or its message is thrown away (B-6.15). Numbers in a client's commands are checked where they are read (B-6.1), and the frame that a client says it has finds an old frame only through its low four bits |
| A6.3 | `ClientFrameBuilder` is a value with a copy of the world, and returns the frame and its message. Only the server's actor stores them and sends them, in the players' order. The Thread Sanitizer has nothing to report |

## Standard audit

| Id | Result |
| --- | --- |
| S1 | Swift 6 mode, Debug and Release built from nothing with no warning |
| S2 | `swift format lint --strict` reports nothing |
| S3 | None of the listed escapes. One `unsafe` expression, in `GameServer+Level.swift`: `String(format:)` with a constant format and one number, for C's `%g` |
| S4 | No C idioms: the state of the server and of a client are enums, what the game asks for are values, and an entity's owner is a reference that notices when its place was used again |
| S5 | Every declaration has its comment, private ones and test helpers included; test functions are named by their titles |
| S6 | The longest new Swift file has 275 lines, and no function has more than 45 |
| S7 | A client's packet is taken apart as a whole first; a damaged one drops the client. A map that can't be read ends the start of the level with a message |
| S8 | Limits, damaged demos, hostile players and lost packets are tested. The deferred-test ledger is empty |
| S9 | `verify.sh` checks the licence lines. The captures hold counts and SHA-256 sums, and nothing of the maps |
| S10 | `check-imports.sh` passes. Comments cite id's files |
| S11 | The players' frames give the same packets with `com_parallel` 0 and 1. B-6.1 to B-6.26 are recorded in `id-bugs.md` with their decisions and tests |

## Found in this phase

Twenty-six rows, B-6.1 to B-6.26, listed in [id-bugs.md](id-bugs.md). B-6.4 was our own mistake. The owner decided all the others but B-6.23, whose fix in the reference changes no result. Two came up when the scripted players ran against id's server: it stopped at the start of a new unit (B-6.23), and when a player who had reconnected was refused (B-6.24).

The comparison also found mistakes in our tests, but none in the port's server: once the twins agreed, every packet was id's.

## The retail game

The retail game, version 3.20 for Windows from GOG, was checked in CrossOver (D-20).

| Bug | What the retail game did |
| --- | --- |
| B-6.10 | Confirmed. A speaker with a fade of 4 was sent with 0, which is heard everywhere |
| B-6.26 | Confirmed. Of two humming machines near a player, it told the player only of the one in view, and never of the one 268 units away around a corner |

The others weren't tried: they need a changed client, a second player or a damaged file, or stop the program.

## Differences from id's code that aren't bugs

- A client's packet with damage anywhere is refused whole, where id's server acts on what stands in front of it.
- The engine owns the shared part of all 1,024 entities, and the game keeps its own part beside it.
- What only a mistake in the game can ask for ends the level with a message, not the program.
- A map whose file name would be longer than 63 characters is refused too, not only a long name.
- `status` for a client of another protocol answers with version 3.19.

## Left for later

- Saves, level files and the return to a visited level (Phase 9).
- UDP, downloads, the master servers and answers to remote commands (Phase 17). Until then a download is answered as missing.
- The client that takes all this in (Phase 10).
